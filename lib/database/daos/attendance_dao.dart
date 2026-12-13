import 'package:drift/drift.dart';

import '../app_database.dart';

part 'attendance_dao.g.dart';

@DriftAccessor(tables: [AttendanceRecords, Members])
class AttendanceDao extends DatabaseAccessor<AppDatabase>
    with _$AttendanceDaoMixin {
  AttendanceDao(super.db);

  Future<AttendanceRecord?> getOpenAttendanceForMember(int memberId) =>
      (select(attendanceRecords)
            ..where(
              (row) => row.memberId.equals(memberId) & row.checkOutAt.isNull(),
            )
            ..orderBy([(row) => OrderingTerm.desc(row.checkInAt)])
            ..limit(1))
          .getSingleOrNull();

  Future<int> insertCheckIn({
    required int memberId,
    required String source,
    String? notes,
  }) async {
    return transaction(() async {
      final member = await (select(
        members,
      )..where((row) => row.id.equals(memberId))).getSingleOrNull();
      if (member == null) throw StateError('Member was not found.');
      if (member.status != 'active') {
        throw StateError('Archived members cannot check in.');
      }
      final openRecord = await getOpenAttendanceForMember(memberId);
      if (openRecord != null) {
        throw StateError('This member already has an open attendance session.');
      }
      return into(attendanceRecords).insert(
        AttendanceRecordsCompanion.insert(
          memberId: memberId,
          source: Value(source),
          notes: notes == null || notes.trim().isEmpty
              ? const Value.absent()
              : Value(notes.trim()),
        ),
      );
    });
  }

  Future<void> closeAttendance(int recordId) async {
    final record = await (select(
      attendanceRecords,
    )..where((row) => row.id.equals(recordId))).getSingleOrNull();
    if (record == null) throw StateError('Attendance record was not found.');
    if (record.checkOutAt != null) {
      throw StateError('This attendance session is already checked out.');
    }
    await (update(attendanceRecords)
          ..where((row) => row.id.equals(recordId) & row.checkOutAt.isNull()))
        .write(AttendanceRecordsCompanion(checkOutAt: Value(DateTime.now())));
  }

  Future<List<AttendanceRecord>> getAttendanceHistory({
    DateTime? from,
    DateTime? to,
    int? memberId,
  }) {
    final query = select(attendanceRecords);
    query.where((row) {
      Expression<bool> predicate = const Constant(true);
      if (from != null) {
        predicate = predicate & row.checkInAt.isBiggerOrEqualValue(from);
      }
      if (to != null) {
        predicate = predicate & row.checkInAt.isSmallerOrEqualValue(to);
      }
      if (memberId != null) {
        predicate = predicate & row.memberId.equals(memberId);
      }
      return predicate;
    });
    query.orderBy([(row) => OrderingTerm.desc(row.checkInAt)]);
    return query.get();
  }
}
