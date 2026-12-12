import 'package:drift/drift.dart';

import '../database/app_database.dart';

class DashboardActiveSubscription {
  const DashboardActiveSubscription({
    required this.member,
    required this.subscription,
    required this.plan,
  });

  final Member member;
  final Subscription subscription;
  final MembershipPlan plan;
}

class DashboardAttendanceEntry {
  const DashboardAttendanceEntry({
    required this.member,
    required this.attendance,
  });

  final Member member;
  final AttendanceRecord attendance;
}

class DashboardCollectionEntry {
  const DashboardCollectionEntry({required this.member, required this.payment});

  final Member member;
  final Payment payment;
}

class DashboardSummary {
  const DashboardSummary({
    required this.totalMembers,
    required this.activeMembers,
    required this.activeSubscriptions,
    required this.todayAttendance,
    required this.todayCollectionsMinorUnits,
  });

  final int totalMembers;
  final int activeMembers;
  final int activeSubscriptions;
  final int todayAttendance;
  final int todayCollectionsMinorUnits;
}

class DashboardRepository {
  DashboardRepository(this._database);

  final AppDatabase _database;

  Future<List<DashboardActiveSubscription>> getActiveSubscriptions() async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final subscriptions = _database.subscriptions;
    final members = _database.members;
    final plans = _database.membershipPlans;
    final query = _database.select(subscriptions).join([
      innerJoin(members, members.id.equalsExp(subscriptions.memberId)),
      innerJoin(plans, plans.id.equalsExp(subscriptions.planId)),
    ]);
    query.where(
      subscriptions.status.equals('active') &
          subscriptions.startDate.isSmallerOrEqualValue(today) &
          subscriptions.endDate.isBiggerOrEqualValue(today),
    );
    query.orderBy([OrderingTerm.asc(members.fullName)]);
    final rows = await query.get();
    return [
      for (final row in rows)
        DashboardActiveSubscription(
          member: row.readTable(members),
          subscription: row.readTable(subscriptions),
          plan: row.readTable(plans),
        ),
    ];
  }

  Future<List<Member>> getMembers({bool activeOnly = false}) {
    final query = _database.select(_database.members)
      ..orderBy([(member) => OrderingTerm.asc(member.fullName)]);
    if (activeOnly) {
      query.where((member) => member.status.equals('active'));
    }
    return query.get();
  }

  Future<List<DashboardAttendanceEntry>> getTodayAttendance() async {
    final (start, end) = _todayRange();
    final attendance = _database.attendanceRecords;
    final members = _database.members;
    final query = _database.select(attendance).join([
      innerJoin(members, members.id.equalsExp(attendance.memberId)),
    ]);
    query
      ..where(
        attendance.checkInAt.isBiggerOrEqualValue(start) &
            attendance.checkInAt.isSmallerThanValue(end),
      )
      ..orderBy([OrderingTerm.desc(attendance.checkInAt)]);
    final rows = await query.get();
    return [
      for (final row in rows)
        DashboardAttendanceEntry(
          member: row.readTable(members),
          attendance: row.readTable(attendance),
        ),
    ];
  }

  Future<List<DashboardCollectionEntry>> getTodayCollections() async {
    final (start, end) = _todayRange();
    final payments = _database.payments;
    final members = _database.members;
    final query = _database.select(payments).join([
      innerJoin(members, members.id.equalsExp(payments.memberId)),
    ]);
    query
      ..where(
        payments.status.equals('completed') &
            payments.paidAt.isBiggerOrEqualValue(start) &
            payments.paidAt.isSmallerThanValue(end),
      )
      ..orderBy([OrderingTerm.desc(payments.paidAt)]);
    final rows = await query.get();
    return [
      for (final row in rows)
        DashboardCollectionEntry(
          member: row.readTable(members),
          payment: row.readTable(payments),
        ),
    ];
  }

  Future<DashboardSummary> loadSummary() async {
    final (start, end) = _todayRange();
    final values = await Future.wait<int>([
      _count('SELECT COUNT(*) AS value FROM members'),
      _count("SELECT COUNT(*) AS value FROM members WHERE status = 'active'"),
      _countActiveSubscriptions(),
      _countTodayAttendance(start, end),
      _sumTodayCollections(start, end),
    ]);

    return DashboardSummary(
      totalMembers: values[0],
      activeMembers: values[1],
      activeSubscriptions: values[2],
      todayAttendance: values[3],
      todayCollectionsMinorUnits: values[4],
    );
  }

  Future<int> _countActiveSubscriptions() async =>
      (await getActiveSubscriptions()).length;

  Future<int> _countTodayAttendance(DateTime start, DateTime end) async {
    final count = _database.attendanceRecords.id.count();
    final query = _database.selectOnly(_database.attendanceRecords)
      ..addColumns([count])
      ..where(
        _database.attendanceRecords.checkInAt.isBiggerOrEqualValue(start) &
            _database.attendanceRecords.checkInAt.isSmallerThanValue(end),
      );
    return (await query.getSingle()).read(count) ?? 0;
  }

  Future<int> _sumTodayCollections(DateTime start, DateTime end) async {
    final payments = _database.payments;
    final total = payments.amountMinorUnits.sum();
    final query = _database.selectOnly(payments)
      ..addColumns([total])
      ..where(
        payments.status.equals('completed') &
            payments.paidAt.isBiggerOrEqualValue(start) &
            payments.paidAt.isSmallerThanValue(end),
      );
    return (await query.getSingle()).read(total) ?? 0;
  }

  (DateTime, DateTime) _todayRange() {
    final now = DateTime.now();
    final start = DateTime(now.year, now.month, now.day);
    return (start, start.add(const Duration(days: 1)));
  }

  Future<int> _count(String sql) async {
    final row = await _database.customSelect(sql).getSingle();
    return row.read<int>('value');
  }
}
