import 'package:drift/drift.dart';
import 'package:gym_management_flutter/app/app.locator.dart';
import 'package:gym_management_flutter/auth/auth_session_service.dart';
import 'package:gym_management_flutter/auth/role_permissions.dart';
import 'package:gym_management_flutter/database/app_database.dart';
import 'package:gym_management_flutter/repositories/membership_plan_repository.dart';
import 'package:stacked/stacked.dart';

class MembershipPlansViewModel extends BaseViewModel {
  MembershipPlansViewModel()
      : _repository = locator<LocalMembershipPlanRepository>(),
        _session = locator<AuthSessionService>();

  final LocalMembershipPlanRepository _repository;
  final AuthSessionService _session;

  List<MembershipPlan> plans = [];
  String? errorMessage;

  bool get canManage =>
      _session.can(AppPermission.manageMembershipPlans);

  Future<void> initialise() async {
    if (!canManage) {
      errorMessage = 'You do not have permission to manage membership plans.';
      notifyListeners();
      return;
    }
    setBusy(true);
    errorMessage = null;
    try {
      plans = await _repository.getAllPlans();
    } catch (_) {
      errorMessage = 'Membership plans could not be loaded.';
    } finally {
      setBusy(false);
    }
  }

  Future<void> addPlan({
    required String name,
    required int durationDays,
    required int priceMinorUnits,
    String? description,
  }) async {
    if (!canManage) throw StateError('Plan management is not permitted.');
    await _repository.addPlan(
      MembershipPlansCompanion.insert(
        name: name.trim(),
        durationDays: durationDays,
        priceMinorUnits: priceMinorUnits,
        description: description == null || description.trim().isEmpty
            ? const Value.absent()
            : Value(description.trim()),
        currencyCode: const Value('PKR'),
      ),
    );
    await initialise();
  }

  Future<void> updatePlan({
    required MembershipPlan plan,
    required String name,
    required int durationDays,
    required int priceMinorUnits,
    String? description,
  }) async {
    if (!canManage) throw StateError('Plan management is not permitted.');
    await _repository.updatePlan(
      plan.copyWith(
        name: name.trim(),
        durationDays: durationDays,
        priceMinorUnits: priceMinorUnits,
        description: Value(description?.trim().isEmpty ?? true
            ? null
            : description!.trim()),
      ),
    );
    await initialise();
  }

  Future<void> setActive(MembershipPlan plan, bool isActive) async {
    if (!canManage) throw StateError('Plan management is not permitted.');
    await _repository.setPlanActive(plan.id, isActive);
    await initialise();
  }
}
