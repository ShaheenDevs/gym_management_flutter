import '../database/app_database.dart';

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

  Future<DashboardSummary> loadSummary() async {
    final values = await Future.wait<int>([
      _count('SELECT COUNT(*) AS value FROM members'),
      _count("SELECT COUNT(*) AS value FROM members WHERE status = 'active'"),
      _count(
        "SELECT COUNT(*) AS value FROM subscriptions "
        "WHERE status = 'active' AND date(end_date) >= date('now', 'localtime')",
      ),
      _count(
        "SELECT COUNT(*) AS value FROM attendance_records "
        "WHERE date(check_in_at) = date('now', 'localtime')",
      ),
      _count(
        "SELECT COALESCE(SUM(amount_minor_units), 0) AS value FROM payments "
        "WHERE status = 'completed' "
        "AND date(paid_at) = date('now', 'localtime')",
      ),
    ]);

    return DashboardSummary(
      totalMembers: values[0],
      activeMembers: values[1],
      activeSubscriptions: values[2],
      todayAttendance: values[3],
      todayCollectionsMinorUnits: values[4],
    );
  }

  Future<int> _count(String sql) async {
    final row = await _database.customSelect(sql).getSingle();
    return row.read<int>('value');
  }
}
