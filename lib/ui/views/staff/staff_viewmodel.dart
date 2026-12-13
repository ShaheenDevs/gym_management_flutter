import 'package:drift/drift.dart';
import 'package:gym_management_flutter/app/app.locator.dart';
import 'package:gym_management_flutter/auth/auth_session_service.dart';
import 'package:gym_management_flutter/auth/role_permissions.dart';
import 'package:gym_management_flutter/database/app_database.dart';
import 'package:gym_management_flutter/repositories/staff_repository.dart';
import 'package:stacked/stacked.dart';

class StaffViewModel extends BaseViewModel {
  StaffViewModel()
    : _repository = StaffRepository(locator<AppDatabase>()),
      _session = locator<AuthSessionService>();

  final StaffRepository _repository;
  final AuthSessionService _session;

  List<StaffProfile> staff = [];
  List<StaffSchedule> schedules = [];
  List<StaffSalaryPayment> salaryPayments = [];
  String? errorMessage;
  String? successMessage;
  DateTime? scheduleFrom;
  DateTime? scheduleTo;
  DateTime? salaryFrom;
  DateTime? salaryTo;

  bool get canManage => _session.can(AppPermission.manageStaff);

  Future<void> initialise() async {
    if (!canManage) {
      errorMessage = 'You do not have permission to manage trainers and staff.';
      notifyListeners();
      return;
    }
    setBusy(true);
    errorMessage = null;
    try {
      staff = await _repository.getStaff();
      schedules = await _repository.getSchedules(
        from: scheduleFrom,
        to: scheduleTo == null
            ? null
            : DateTime(
                scheduleTo!.year,
                scheduleTo!.month,
                scheduleTo!.day,
                23,
                59,
                59,
                999,
              ),
      );
      salaryPayments = await _repository.getSalaryPayments(
        from: salaryFrom,
        to: salaryTo == null
            ? null
            : DateTime(
                salaryTo!.year,
                salaryTo!.month,
                salaryTo!.day,
                23,
                59,
                59,
                999,
              ),
      );
    } catch (_) {
      errorMessage = 'Staff data could not be loaded. Please retry.';
    } finally {
      setBusy(false);
    }
  }

  Future<void> addStaff({
    required String fullName,
    required String staffType,
    required String designation,
    required String phone,
    String? email,
    required int monthlySalaryMinorUnits,
    required DateTime joiningDate,
    String? notes,
  }) async {
    _requirePermission();
    if (fullName.trim().isEmpty ||
        phone.trim().isEmpty ||
        designation.trim().isEmpty) {
      throw StateError('Name, designation and phone are required.');
    }
    if (monthlySalaryMinorUnits < 0) {
      throw StateError('Salary cannot be negative.');
    }
    await _repository.addStaff(
      StaffProfilesCompanion.insert(
        fullName: fullName.trim(),
        staffType: staffType,
        designation: designation.trim(),
        phone: phone.trim(),
        email: email == null || email.trim().isEmpty
            ? const Value.absent()
            : Value(email.trim()),
        monthlySalaryMinorUnits: Value(monthlySalaryMinorUnits),
        joiningDate: joiningDate,
        notes: notes == null || notes.trim().isEmpty
            ? const Value.absent()
            : Value(notes.trim()),
      ),
    );
    successMessage = 'Staff profile added.';
    await initialise();
  }

  Future<void> updateStaff({
    required StaffProfile profile,
    required String fullName,
    required String staffType,
    required String designation,
    required String phone,
    String? email,
    required int monthlySalaryMinorUnits,
    required DateTime joiningDate,
    String? notes,
  }) async {
    _requirePermission();
    if (fullName.trim().isEmpty ||
        phone.trim().isEmpty ||
        designation.trim().isEmpty) {
      throw StateError('Name, designation and phone are required.');
    }
    if (monthlySalaryMinorUnits < 0) {
      throw StateError('Salary cannot be negative.');
    }
    await _repository.updateStaff(
      profile.copyWith(
        fullName: fullName.trim(),
        staffType: staffType,
        designation: designation.trim(),
        phone: phone.trim(),
        email: Value(
          email == null || email.trim().isEmpty ? null : email.trim(),
        ),
        monthlySalaryMinorUnits: monthlySalaryMinorUnits,
        joiningDate: joiningDate,
        notes: Value(
          notes == null || notes.trim().isEmpty ? null : notes.trim(),
        ),
        updatedAt: DateTime.now(),
      ),
    );
    successMessage = 'Staff profile updated.';
    await initialise();
  }

  Future<void> setStaffStatus(int id, String status) async {
    _requirePermission();
    await _repository.setStaffStatus(id, status);
    successMessage = status == 'active'
        ? 'Staff member activated.'
        : 'Staff member deactivated.';
    await initialise();
  }

  Future<void> addSchedule({
    required int staffId,
    required String title,
    required DateTime startAt,
    required DateTime endAt,
    String? notes,
  }) async {
    _requirePermission();
    if (title.trim().isEmpty) throw StateError('Shift title is required.');
    await _repository.addSchedule(
      StaffSchedulesCompanion.insert(
        staffId: staffId,
        title: title.trim(),
        startAt: startAt,
        endAt: endAt,
        notes: notes == null || notes.trim().isEmpty
            ? const Value.absent()
            : Value(notes.trim()),
      ),
    );
    successMessage = 'Shift scheduled.';
    await initialise();
  }

  Future<void> updateSchedule({
    required StaffSchedule schedule,
    required int staffId,
    required String title,
    required DateTime startAt,
    required DateTime endAt,
    String? notes,
  }) async {
    _requirePermission();
    if (title.trim().isEmpty) throw StateError('Shift title is required.');
    await _repository.updateSchedule(
      schedule.copyWith(
        staffId: staffId,
        title: title.trim(),
        startAt: startAt,
        endAt: endAt,
        notes: Value(
          notes == null || notes.trim().isEmpty ? null : notes.trim(),
        ),
      ),
    );
    successMessage = 'Shift updated.';
    await initialise();
  }

  Future<void> setScheduleStatus(int id, String status) async {
    _requirePermission();
    await _repository.setScheduleStatus(id, status);
    successMessage = status == 'cancelled'
        ? 'Shift cancelled.'
        : 'Shift marked as completed.';
    await initialise();
  }

  Future<void> addSalaryPayment({
    required int staffId,
    required DateTime periodStart,
    required DateTime periodEnd,
    required int amountMinorUnits,
    required String paymentMethod,
    String? reference,
    String? notes,
  }) async {
    _requirePermission();
    await _repository.addSalaryPayment(
      StaffSalaryPaymentsCompanion.insert(
        staffId: staffId,
        periodStart: periodStart,
        periodEnd: periodEnd,
        amountMinorUnits: amountMinorUnits,
        paymentMethod: Value(paymentMethod),
        reference: reference == null || reference.trim().isEmpty
            ? const Value.absent()
            : Value(reference.trim()),
        notes: notes == null || notes.trim().isEmpty
            ? const Value.absent()
            : Value(notes.trim()),
      ),
    );
    successMessage = 'Salary payment recorded.';
    await initialise();
  }

  Future<void> filterSchedules({DateTime? from, DateTime? to}) async {
    _requirePermission();
    scheduleFrom = from;
    scheduleTo = to;
    setBusy(true);
    try {
      schedules = await _repository.getSchedules(
        from: from,
        to: to == null
            ? null
            : DateTime(to.year, to.month, to.day, 23, 59, 59, 999),
      );
      errorMessage = null;
    } catch (_) {
      errorMessage = 'Schedule filter could not be applied.';
    } finally {
      setBusy(false);
    }
  }

  Future<void> filterSalaryPayments({DateTime? from, DateTime? to}) async {
    _requirePermission();
    salaryFrom = from;
    salaryTo = to;
    setBusy(true);
    try {
      salaryPayments = await _repository.getSalaryPayments(
        from: from,
        to: to == null
            ? null
            : DateTime(to.year, to.month, to.day, 23, 59, 59, 999),
      );
      errorMessage = null;
    } catch (_) {
      errorMessage = 'Salary date filter could not be applied.';
    } finally {
      setBusy(false);
    }
  }

  void _requirePermission() {
    if (!canManage) {
      throw StateError('Staff management permission is required.');
    }
  }
}
