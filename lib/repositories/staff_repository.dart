import '../database/app_database.dart';

class StaffRepository {
  StaffRepository(this._database) : _dao = _database.staffDao;

  final AppDatabase _database;
  final dynamic _dao;

  Future<List<StaffProfile>> getStaff({String? staffType, String? status}) =>
      _dao.getStaff(staffType: staffType, status: status);

  Future<StaffProfile?> getStaffById(int id) => _dao.getStaffById(id);

  Future<int> addStaff(StaffProfilesCompanion profile) =>
      _dao.insertStaff(profile);

  Future<bool> updateStaff(StaffProfile profile) => _dao.updateStaff(profile);

  Future<int> setStaffStatus(int id, String status) =>
      _dao.setStaffStatus(id, status);

  Future<List<StaffSchedule>> getSchedules({
    int? staffId,
    DateTime? from,
    DateTime? to,
  }) =>
      _dao.getSchedules(staffId: staffId, from: from, to: to);

  Future<int> addSchedule(StaffSchedulesCompanion schedule) =>
      _dao.insertSchedule(schedule);

  Future<int> updateSchedule(StaffSchedule schedule) =>
      _dao.updateSchedule(schedule);

  Future<List<StaffSalaryPayment>> getSalaryPayments({
    int? staffId,
    DateTime? from,
    DateTime? to,
  }) =>
      _dao.getSalaryPayments(staffId: staffId, from: from, to: to);

  Future<int> addSalaryPayment(StaffSalaryPaymentsCompanion payment) =>
      _dao.insertSalaryPayment(payment);
}
