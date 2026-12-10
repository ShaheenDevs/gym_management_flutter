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
  List<AttendanceRecord> records = [];

  bool get canMarkAttendance => _session.can(AppPermission.markAttendance);

  Future<void> initialise() async {
    if (!canMarkAttendance) {
      errorMessage = 'You do not have permission to mark attendance.';
      notifyListeners();
      return;
    }
    setBusy(true);
    errorMessage = null;
    try {
      records = await _repository.getHistory(
        from: DateTime(DateTime.now().year, DateTime.now().month, DateTime.now().day),
      );
    } catch (_) {
      errorMessage = 'Attendance could not be loaded. Please retry.';
    } finally {
      setBusy(false);
    }
  }

  Future<void> checkInByCode(String code) async {
    if (!canMarkAttendance) throw StateError('Attendance permission is required.');
    setBusy(true);
    errorMessage = null;
    successMessage = null;
    try {
      final normalized = code.trim();
      if (normalized.isEmpty) throw StateError('Enter a member ID or code.');
      final member = await _database.memberDao.getMemberByCode(normalized);
      if (member == null) throw StateError('No member found for this code.');
      await _repository.checkIn(memberId: member.id, source: 'manual');
      successMessage = '${member.fullName} checked in successfully.';
      memberCode = '';
      await initialise();
    } catch (error) {
      errorMessage = error is StateError ? error.message : 'Check-in failed. Please retry.';
    } finally {
      setBusy(false);
      notifyListeners();
    }
  }

  Future<void> checkOut(int recordId) async {
    if (!canMarkAttendance) throw StateError('Attendance permission is required.');
    setBusy(true);
    errorMessage = null;
    successMessage = null;
    try {
      await _repository.checkOut(recordId);
      successMessage = 'Member checked out successfully.';
      await initialise();
    } catch (error) {
      errorMessage = error is StateError ? error.message : 'Check-out failed. Please retry.';
    } finally {
      setBusy(false);
      notifyListeners();
    }
  }
}
