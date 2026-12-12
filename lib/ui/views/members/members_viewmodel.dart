import 'package:drift/drift.dart';
import 'package:gym_management_flutter/app/app.locator.dart';
import 'package:gym_management_flutter/auth/auth_session_service.dart';
import 'package:gym_management_flutter/auth/role_permissions.dart';
import 'package:gym_management_flutter/database/app_database.dart';
import 'package:gym_management_flutter/repositories/member_repository.dart';
import 'package:stacked/stacked.dart';

enum MemberStatusFilter { active, archived, all }

class MembersViewModel extends BaseViewModel {
  MembersViewModel()
    : _repository = locator<LocalMemberRepository>(),
      _session = locator<AuthSessionService>();

  final LocalMemberRepository _repository;
  final AuthSessionService _session;
  bool get canManage => _session.can(AppPermission.manageMembers);

  List<Member> members = [];
  String searchQuery = '';
  MemberStatusFilter statusFilter = MemberStatusFilter.active;
  String? errorMessage;

  String? get _statusValue => switch (statusFilter) {
    MemberStatusFilter.active => 'active',
    MemberStatusFilter.archived => 'archived',
    MemberStatusFilter.all => null,
  };

  Future<void> initialise() async {
    if (!canManage) {
      errorMessage = 'You do not have permission to manage members.';
      notifyListeners();
      return;
    }
    setBusy(true);
    errorMessage = null;
    try {
      members = await _repository.searchMembers(
        searchQuery,
        status: _statusValue,
      );
    } catch (_) {
      errorMessage = 'Members could not be loaded. Please try again.';
    } finally {
      setBusy(false);
    }
  }

  Future<void> setStatusFilter(MemberStatusFilter value) async {
    statusFilter = value;
    await initialise();
  }

  Future<void> search(String value) async {
    searchQuery = value;
    await initialise();
  }

  Future<MemberHistory> getMemberHistory(int id) =>
      _repository.getMemberHistory(id);

  Future<void> addMember({
    required String fullName,
    required String phone,
    String? email,
    String? address,
    String? gender,
    DateTime? dateOfBirth,
    String? emergencyContactName,
    String? emergencyContactPhone,
    String? notes,
  }) async {
    if (!canManage) throw StateError('Member management is not permitted.');
    final now = DateTime.now();
    await _repository.addMember(
      MembersCompanion.insert(
        memberCode: 'GYM-${now.microsecondsSinceEpoch}',
        fullName: fullName.trim(),
        phone: phone.trim(),
        email: email == null || email.trim().isEmpty
            ? const Value.absent()
            : Value(email.trim()),
        address: address == null || address.trim().isEmpty
            ? const Value.absent()
            : Value(address.trim()),
        gender: gender == null || gender.isEmpty
            ? const Value.absent()
            : Value(gender),
        dateOfBirth: dateOfBirth == null
            ? const Value.absent()
            : Value(dateOfBirth),
        emergencyContactName:
            emergencyContactName == null || emergencyContactName.trim().isEmpty
            ? const Value.absent()
            : Value(emergencyContactName.trim()),
        emergencyContactPhone:
            emergencyContactPhone == null ||
                emergencyContactPhone.trim().isEmpty
            ? const Value.absent()
            : Value(emergencyContactPhone.trim()),
        notes: notes == null || notes.trim().isEmpty
            ? const Value.absent()
            : Value(notes.trim()),
        registrationDate: now,
      ),
    );
    await initialise();
  }

  Future<void> updateMember({
    required Member member,
    required String fullName,
    required String phone,
    String? email,
    String? address,
    String? gender,
    DateTime? dateOfBirth,
    String? emergencyContactName,
    String? emergencyContactPhone,
    String? notes,
  }) async {
    if (!canManage) throw StateError('Member management is not permitted.');
    await _repository.updateMember(
      member.copyWith(
        fullName: fullName.trim(),
        phone: phone.trim(),
        email: Value(
          email == null || email.trim().isEmpty ? null : email.trim(),
        ),
        address: Value(
          address == null || address.trim().isEmpty ? null : address.trim(),
        ),
        gender: Value(gender == null || gender.isEmpty ? null : gender),
        dateOfBirth: Value(dateOfBirth),
        emergencyContactName: Value(
          emergencyContactName == null || emergencyContactName.trim().isEmpty
              ? null
              : emergencyContactName.trim(),
        ),
        emergencyContactPhone: Value(
          emergencyContactPhone == null || emergencyContactPhone.trim().isEmpty
              ? null
              : emergencyContactPhone.trim(),
        ),
        notes: Value(
          notes == null || notes.trim().isEmpty ? null : notes.trim(),
        ),
        updatedAt: DateTime.now(),
      ),
    );
    await initialise();
  }

  Future<void> archiveMember(int id) async {
    if (!canManage) throw StateError('Member management is not permitted.');
    await _repository.archiveMember(id);
    await initialise();
  }

  Future<void> activateMember(int id) async {
    if (!canManage) throw StateError('Member management is not permitted.');
    try {
      final updatedCount = await _repository.activateMember(id);
      if (updatedCount == 0) {
        throw StateError('The selected member could not be found.');
      }
      statusFilter = MemberStatusFilter.active;
      await initialise();
    } catch (_) {
      errorMessage = 'Member could not be activated. Please try again.';
      notifyListeners();
    }
  }
}
