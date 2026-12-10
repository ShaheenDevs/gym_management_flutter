import 'package:drift/drift.dart';

import '../database/app_database.dart';
import '../database/daos/membership_plan_dao.dart';

abstract interface class MembershipPlanRepository {
  Future<List<MembershipPlan>> getAllPlans();
  Future<List<MembershipPlan>> getActivePlans();
  Stream<List<MembershipPlan>> watchAllPlans();
  Future<MembershipPlan?> getPlanById(int id);
  Future<int> addPlan(MembershipPlansCompanion plan);
  Future<bool> updatePlan(MembershipPlan plan);
  Future<int> setPlanActive(int id, bool isActive);
}

class LocalMembershipPlanRepository implements MembershipPlanRepository {
  LocalMembershipPlanRepository(AppDatabase database)
      : _dao = database.membershipPlanDao;

  final MembershipPlanDao _dao;

  @override
  Future<List<MembershipPlan>> getAllPlans() => _dao.getAllPlans();

  @override
  Future<List<MembershipPlan>> getActivePlans() => _dao.getActivePlans();

  @override
  Stream<List<MembershipPlan>> watchAllPlans() => _dao.watchAllPlans();

  @override
  Future<MembershipPlan?> getPlanById(int id) => _dao.getPlanById(id);

  @override
  Future<int> addPlan(MembershipPlansCompanion plan) async {
    final name = plan.name.value.trim();
    final duration = plan.durationDays.value;
    final price = plan.priceMinorUnits.value;
    final currency = plan.currencyCode.present
        ? plan.currencyCode.value.trim().toUpperCase()
        : 'PKR';

    if (name.isEmpty) {
      throw ArgumentError.value(
        plan.name.value,
        'name',
        'Plan name is required.',
      );
    }
    if (duration <= 0) {
      throw ArgumentError.value(
        duration,
        'durationDays',
        'Duration must be positive.',
      );
    }
    if (price < 0) {
      throw ArgumentError.value(
        price,
        'priceMinorUnits',
        'Price cannot be negative.',
      );
    }
    if (currency.length != 3) {
      throw ArgumentError.value(
        currency,
        'currencyCode',
        'Use a 3-letter currency code.',
      );
    }

    return _dao.insertPlan(
      plan.copyWith(
        name: Value(name),
        currencyCode: Value(currency),
        updatedAt: Value(DateTime.now()),
      ),
    );
  }

  @override
  Future<bool> updatePlan(MembershipPlan plan) async {
    final name = plan.name.trim();
    if (name.isEmpty) {
      throw ArgumentError.value(name, 'name', 'Plan name is required.');
    }
    if (plan.durationDays <= 0) {
      throw ArgumentError.value(
        plan.durationDays,
        'durationDays',
        'Duration must be positive.',
      );
    }
    if (plan.priceMinorUnits < 0) {
      throw ArgumentError.value(
        plan.priceMinorUnits,
        'priceMinorUnits',
        'Price cannot be negative.',
      );
    }
    if (plan.currencyCode.trim().length != 3) {
      throw ArgumentError.value(
        plan.currencyCode,
        'currencyCode',
        'Use a 3-letter currency code.',
      );
    }

    return _dao.updatePlan(
      plan.copyWith(
        name: name,
        currencyCode: plan.currencyCode.trim().toUpperCase(),
      ),
    );
  }

  @override
  Future<int> setPlanActive(int id, bool isActive) =>
      _dao.setPlanActive(id, isActive);
}
