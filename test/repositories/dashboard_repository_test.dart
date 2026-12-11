import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_management_flutter/database/app_database.dart';
import 'package:gym_management_flutter/repositories/dashboard_repository.dart';

void main() {
  late AppDatabase database;
  late DashboardRepository repository;

  setUp(() {
    database = AppDatabase.forTesting(NativeDatabase.memory());
    repository = DashboardRepository(database);
  });

  tearDown(() async {
    await database.close();
  });

  test('returns zero values for a new gym database', () async {
    final summary = await repository.loadSummary();

    expect(summary.totalMembers, 0);
    expect(summary.activeMembers, 0);
    expect(summary.activeSubscriptions, 0);
    expect(summary.todayAttendance, 0);
    expect(summary.todayCollectionsMinorUnits, 0);
  });

  test('counts members from the local database', () async {
    await database
        .into(database.members)
        .insert(
          MembersCompanion.insert(
            memberCode: 'GYM-001',
            fullName: 'Ayesha Khan',
            phone: '03001234567',
            registrationDate: DateTime(2026, 1, 1),
          ),
        );

    final summary = await repository.loadSummary();

    expect(summary.totalMembers, 1);
    expect(summary.activeMembers, 1);
  });
}
