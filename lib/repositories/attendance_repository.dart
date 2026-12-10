import '../database/app_database.dart';
import '../database/daos/attendance_dao.dart';

class AttendanceRepository {
  AttendanceRepository(AppDatabase database) : _dao = database.attendanceDao;

  final AttendanceDao _dao;

  Future<AttendanceRecord?> getOpenAttendance(int memberId) =>
      _dao.getOpenAttendanceForMember(memberId);

  Future<int> checkIn({
    required int memberId,
    String source = 'manual',
    String? notes,
  }) =>
      _dao.insertCheckIn(memberId: memberId, source: source, notes: notes);

  Future<void> checkOut(int recordId) => _dao.closeAttendance(recordId);

  Future<List<AttendanceRecord>> getHistory({
    DateTime? from,
    DateTime? to,
    int? memberId,
  }) =>
      _dao.getAttendanceHistory(from: from, to: to, memberId: memberId);
}
