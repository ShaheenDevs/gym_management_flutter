import 'package:drift/drift.dart';

import '../app_database.dart';

part 'member_dao.g.dart';

@DriftAccessor(tables: [Members, Subscriptions, Payments, AttendanceRecords])
class MemberDao extends DatabaseAccessor<AppDatabase> with _$MemberDaoMixin {
  MemberDao(super.db);

  Future<List<Member>> getAllMembers({String? status}) {
    final query = select(members);
    if (status != null) query.where((t) => t.status.equals(status));
    query.orderBy([(t) => OrderingTerm.asc(t.fullName)]);
    return query.get();
  }

  Stream<List<Member>> watchAllMembers() =>
      (select(members)..orderBy([(t) => OrderingTerm.asc(t.fullName)])).watch();

  Future<Member?> getMemberById(int id) =>
      (select(members)..where((t) => t.id.equals(id))).getSingleOrNull();

  Future<Member?> getMemberByCode(String code) => (select(
    members,
  )..where((t) => t.memberCode.equals(code))).getSingleOrNull();

  Future<List<Member>> searchMembers(String query, {String? status}) {
    final normalized = query.trim();
    final statement = select(members);
    statement.where((t) {
      final matches = normalized.isEmpty
          ? const Constant(true)
          : t.fullName.contains(normalized) |
                t.phone.contains(normalized) |
                t.memberCode.contains(normalized);
      return status == null ? matches : matches & t.status.equals(status);
    });
    statement.orderBy([(t) => OrderingTerm.asc(t.fullName)]);
    return statement.get();
  }

  Future<List<Subscription>> getMemberSubscriptions(int id) =>
      (select(subscriptions)
            ..where((t) => t.memberId.equals(id))
            ..orderBy([(t) => OrderingTerm.desc(t.startDate)]))
          .get();

  Future<List<Payment>> getMemberPayments(int id) =>
      (select(payments)
            ..where((t) => t.memberId.equals(id))
            ..orderBy([(t) => OrderingTerm.desc(t.paidAt)]))
          .get();

  Future<List<AttendanceRecord>> getMemberAttendance(int id) =>
      (select(attendanceRecords)
            ..where((t) => t.memberId.equals(id))
            ..orderBy([(t) => OrderingTerm.desc(t.checkInAt)]))
          .get();

  Future<int> insertMember(MembersCompanion member) =>
      into(members).insert(member);

  Future<bool> updateMember(Member member) => update(members).replace(member);

  Future<int> archiveMember(int id) =>
      (update(members)..where((t) => t.id.equals(id))).write(
        MembersCompanion(
          status: const Value('archived'),
          updatedAt: Value(DateTime.now()),
        ),
      );

  Future<int> activateMember(int id) =>
      (update(members)..where((t) => t.id.equals(id))).write(
        MembersCompanion(
          status: const Value('active'),
          updatedAt: Value(DateTime.now()),
        ),
      );
}
