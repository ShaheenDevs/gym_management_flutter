import 'package:drift/drift.dart';

import '../app_database.dart';

part 'staff_dao.g.dart';

@DriftAccessor(tables: [StaffProfiles, StaffSchedules, StaffSalaryPayments])
class StaffDao extends DatabaseAccessor<AppDatabase> with _$StaffDaoMixin {
  StaffDao(super.db);

  Future<List<StaffProfile>> getStaff({String? staffType, String? status}) {
    final query = select(staffProfiles);
    query.where((row) {
      Expression<bool> condition = const Constant(true);
      if (staffType != null) {
        condition = condition & row.staffType.equals(staffType);
      }
      if (status != null) condition = condition & row.status.equals(status);
      return condition;
    });
    query.orderBy([(row) => OrderingTerm.asc(row.fullName)]);
    return query.get();
  }

  Future<StaffProfile?> getStaffById(int id) => (select(
    staffProfiles,
  )..where((row) => row.id.equals(id))).getSingleOrNull();

  Future<int> insertStaff(StaffProfilesCompanion profile) {
    if (profile.fullName.value.trim().isEmpty ||
        profile.designation.value.trim().isEmpty ||
        profile.phone.value.trim().isEmpty) {
      throw StateError('Name, designation and phone are required.');
    }
    if (!const {'trainer', 'staff'}.contains(profile.staffType.value)) {
      throw StateError('Staff type must be trainer or staff.');
    }
    if (profile.monthlySalaryMinorUnits.value < 0) {
      throw StateError('Monthly salary cannot be negative.');
    }
    return into(staffProfiles).insert(profile);
  }

  Future<bool> updateStaff(StaffProfile profile) {
    if (profile.fullName.trim().isEmpty ||
        profile.designation.trim().isEmpty ||
        profile.phone.trim().isEmpty) {
      throw StateError('Name, designation and phone are required.');
    }
    if (!const {'trainer', 'staff'}.contains(profile.staffType)) {
      throw StateError('Staff type must be trainer or staff.');
    }
    if (profile.monthlySalaryMinorUnits < 0) {
      throw StateError('Monthly salary cannot be negative.');
    }
    return update(staffProfiles).replace(profile);
  }

  Future<int> setStaffStatus(int id, String status) {
    if (!const {'active', 'inactive'}.contains(status)) {
      throw StateError('Invalid staff status.');
    }
    return (update(staffProfiles)..where((row) => row.id.equals(id))).write(
      StaffProfilesCompanion(
        status: Value(status),
        updatedAt: Value(DateTime.now()),
      ),
    );
  }

  Future<List<StaffSchedule>> getSchedules({
    int? staffId,
    DateTime? from,
    DateTime? to,
  }) {
    final query = select(staffSchedules);
    query.where((row) {
      Expression<bool> condition = const Constant(true);
      if (staffId != null) condition = condition & row.staffId.equals(staffId);
      if (from != null) {
        condition = condition & row.endAt.isBiggerOrEqualValue(from);
      }
      if (to != null) {
        condition = condition & row.startAt.isSmallerOrEqualValue(to);
      }
      return condition;
    });
    query.orderBy([(row) => OrderingTerm.asc(row.startAt)]);
    return query.get();
  }

  Future<int> insertSchedule(StaffSchedulesCompanion schedule) async {
    final start = schedule.startAt.value;
    final end = schedule.endAt.value;
    if (!end.isAfter(start)) {
      throw StateError('Shift end time must be after its start time.');
    }
    final staff = await getStaffById(schedule.staffId.value);
    if (staff == null || staff.status != 'active') {
      throw StateError('Choose an active staff member or trainer.');
    }
    final overlaps =
        await (select(staffSchedules)..where(
              (row) =>
                  row.staffId.equals(schedule.staffId.value) &
                  row.status.equals('scheduled') &
                  row.startAt.isSmallerThanValue(end) &
                  row.endAt.isBiggerThanValue(start),
            ))
            .get();
    if (overlaps.isNotEmpty) {
      throw StateError(
        'This staff member already has a shift during that time.',
      );
    }
    return into(staffSchedules).insert(schedule);
  }

  Future<int> updateSchedule(StaffSchedule schedule) async {
    if (!schedule.endAt.isAfter(schedule.startAt)) {
      throw StateError('Shift end time must be after its start time.');
    }
    final staff = await getStaffById(schedule.staffId);
    if (staff == null || staff.status != 'active') {
      throw StateError('Choose an active staff member or trainer.');
    }
    if (schedule.status == 'scheduled') {
      final overlaps =
          await (select(staffSchedules)..where(
                (row) =>
                    row.id.equals(schedule.id).not() &
                    row.staffId.equals(schedule.staffId) &
                    row.status.equals('scheduled') &
                    row.startAt.isSmallerThanValue(schedule.endAt) &
                    row.endAt.isBiggerThanValue(schedule.startAt),
              ))
              .get();
      if (overlaps.isNotEmpty) {
        throw StateError(
          'This staff member already has a shift during that time.',
        );
      }
    }
    return (update(
      staffSchedules,
    )..where((row) => row.id.equals(schedule.id))).write(
      StaffSchedulesCompanion(
        staffId: Value(schedule.staffId),
        title: Value(schedule.title),
        startAt: Value(schedule.startAt),
        endAt: Value(schedule.endAt),
        status: Value(schedule.status),
        notes: Value(schedule.notes),
      ),
    );
  }

  Future<int> setScheduleStatus(int id, String status) {
    if (!const {'scheduled', 'completed', 'cancelled'}.contains(status)) {
      throw StateError('Invalid shift status.');
    }
    return (update(staffSchedules)..where((row) => row.id.equals(id))).write(
      StaffSchedulesCompanion(status: Value(status)),
    );
  }

  Future<List<StaffSalaryPayment>> getSalaryPayments({
    int? staffId,
    DateTime? from,
    DateTime? to,
  }) {
    final query = select(staffSalaryPayments);
    query.where((row) {
      Expression<bool> condition = const Constant(true);
      if (staffId != null) condition = condition & row.staffId.equals(staffId);
      if (from != null) {
        condition = condition & row.periodEnd.isBiggerOrEqualValue(from);
      }
      if (to != null) {
        condition = condition & row.periodStart.isSmallerOrEqualValue(to);
      }
      return condition;
    });
    query.orderBy([(row) => OrderingTerm.desc(row.paidAt)]);
    return query.get();
  }

  Future<int> insertSalaryPayment(StaffSalaryPaymentsCompanion payment) async {
    if (payment.amountMinorUnits.value <= 0) {
      throw StateError('Salary payment must be greater than zero.');
    }
    if (payment.periodEnd.value.isBefore(payment.periodStart.value)) {
      throw StateError('Salary period end must not be before its start.');
    }
    final staff = await getStaffById(payment.staffId.value);
    if (staff == null) throw StateError('Staff profile was not found.');
    return into(staffSalaryPayments).insert(payment);
  }
}
