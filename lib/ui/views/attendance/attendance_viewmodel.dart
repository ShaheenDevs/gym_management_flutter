import 'package:gym_management_flutter/app/app.locator.dart';
import 'package:gym_management_flutter/auth/auth_session_service.dart';
import 'package:gym_management_flutter/auth/role_permissions.dart';
import 'package:gym_management_flutter/database/app_database.dart';
import 'package:gym_management_flutter/repositories/attendance_repository.dart';
import 'package:stacked/stacked.dart';

class AttendanceViewModel extends BaseViewModel {
  AttendanceViewModel()
    : _database = locator<AppDatabase>(),
      _repository = AttendanceRepository(locator<AppDatabase>()),
      _session = locator<AuthSessionService>();

  final AppDatabase _database;
  final AttendanceRepository _repository;
  final AuthSessionService _session;

  String? errorMessage;
  String? successMessage;
  String memberCode = '';
  int? selectedMemberId;
  List<Member> activeMembers = [];
  List<AttendanceRecord> records = [];
  DateTime? fromDate;
  DateTime? toDate;

  bool get canMarkAttendance => _session.can(AppPermission.markAttendance);

  void selectMember(int? memberId) {
    selectedMemberId = memberId;
    notifyListeners();
  }

  Future<void> initialise() async {
    if (!canMarkAttendance) {
      errorMessage = 'You do not have permission to mark attendance.';
      notifyListeners();
      return;
    }
    setBusy(true);
    errorMessage = null;
    try {
      final today = DateTime.now();
      records = await _repository.getHistory(
        from:
            fromDate ??
            (toDate == null
                ? DateTime(today.year, today.month, today.day)
                : null),
        to: toDate == null
            ? null
            : DateTime(
                toDate!.year,
                toDate!.month,
                toDate!.day,
                23,
                59,
                59,
                999,
              ),
      );
      activeMembers = await _database.memberDao.searchMembers(
        '',
        status: 'active',
      );
    } catch (_) {
      errorMessage = 'Attendance could not be loaded. Please retry.';
    } finally {
      setBusy(false);
    }
  }

  Future<void> setDateRange({DateTime? from, DateTime? to}) async {
    fromDate = from;
    toDate = to != null && fromDate != null && to.isBefore(fromDate!)
        ? null
        : to;
    await initialise();
  }

  Future<void> checkInByCode(String code) async {
    if (!canMarkAttendance) {
      throw StateError('Attendance permission is required.');
    }
    setBusy(true);
    errorMessage = null;
    successMessage = null;
    try {
      final normalized = code.trim();
      if (normalized.isEmpty) throw StateError('Enter a member ID or code.');
      final memberId = int.tryParse(normalized);
      final member =
          (memberId == null
              ? null
              : await _database.memberDao.getMemberById(memberId)) ??
          await _database.memberDao.getMemberByCode(normalized);
      if (member == null) throw StateError('No member found for this code.');
      await _completeCheckIn(member);
    } catch (error) {
      errorMessage = error is StateError
          ? error.message
          : 'Check-in failed. Please retry.';
    } finally {
      setBusy(false);
      notifyListeners();
    }
  }

  Future<void> checkInSelectedMember() async {
    final memberId = selectedMemberId;
    if (memberId == null) {
      errorMessage = 'Select an active member first.';
      successMessage = null;
      notifyListeners();
      return;
    }

    setBusy(true);
    errorMessage = null;
    successMessage = null;
    try {
      final member = await _database.memberDao.getMemberById(memberId);
      if (member == null || member.status != 'active') {
        throw StateError('The selected member is no longer active.');
      }
      await _completeCheckIn(member);
    } catch (error) {
      errorMessage = error is StateError
          ? error.message
          : 'Check-in failed. Please retry.';
    } finally {
      setBusy(false);
      notifyListeners();
    }
  }

  Future<void> _completeCheckIn(Member member) async {
    await _repository.checkIn(memberId: member.id, source: 'manual');
    successMessage = '${member.fullName} checked in successfully.';
    memberCode = '';
    selectedMemberId = null;
    await initialise();
  }

  Future<void> checkOut(int recordId) async {
    if (!canMarkAttendance) {
      throw StateError('Attendance permission is required.');
    }
    setBusy(true);
    errorMessage = null;
    successMessage = null;
    try {
      await _repository.checkOut(recordId);
      successMessage = 'Member checked out successfully.';
      await initialise();
    } catch (error) {
      errorMessage = error is StateError
          ? error.message
          : 'Check-out failed. Please retry.';
    } finally {
      setBusy(false);
      notifyListeners();
    }
  }
}
