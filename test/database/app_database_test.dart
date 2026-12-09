import 'package:drift/drift.dart' show Variable;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_management_flutter/database/app_database.dart';

void main() {
  late AppDatabase database;

  setUp(() {
    database = AppDatabase.forTesting(NativeDatabase.memory());
  });

  tearDown(() async {
    await database.close();
  });

  test('creates the complete version 1 schema on a fresh database', () async {
    final rows = await database.customSelect(
      "SELECT name FROM sqlite_master WHERE type = 'table'",
    ).get();
    final tableNames = rows.map((row) => row.read<String>('name')).toSet();

    expect(
      tableNames,
      containsAll({
        'gym_settings',
        'members',
        'membership_plans',
        'subscriptions',
        'payments',
        'attendance_records',
      }),
    );

    final version = await database.customSelect(
      'PRAGMA user_version',
    ).getSingle();
    expect(version.read<int>('user_version'), 1);
  });

  test('enables SQLite foreign-key enforcement', () async {
    final result = await database.customSelect(
      'PRAGMA foreign_keys',
    ).getSingle();

    expect(result.read<int>('foreign_keys'), 1);
  });

  test('rejects a subscription with a missing member or plan', () async {
    final planId = await database.into(database.membershipPlans).insert(
          MembershipPlansCompanion.insert(
            name: 'Monthly',
            durationDays: 30,
            priceMinorUnits: 500000,
          ),
        );

    await expectLater(
      database.into(database.subscriptions).insert(
            SubscriptionsCompanion.insert(
              memberId: 999,
              planId: planId,
              startDate: DateTime(2026, 1, 1),
              endDate: DateTime(2026, 1, 31),
              priceMinorUnits: 500000,
            ),
          ),
      throwsA(anything),
    );
  });

  test('keeps member records protected while dependent records exist', () async {
    final memberId = await database.into(database.members).insert(
          MembersCompanion.insert(
            memberCode: 'GYM-FK-001',
            fullName: 'Test Member',
            phone: '03000000000',
            registrationDate: DateTime(2026, 1, 1),
          ),
        );
    final planId = await database.into(database.membershipPlans).insert(
          MembershipPlansCompanion.insert(
            name: 'Monthly',
            durationDays: 30,
            priceMinorUnits: 500000,
          ),
        );

    await database.into(database.subscriptions).insert(
          SubscriptionsCompanion.insert(
            memberId: memberId,
            planId: planId,
            startDate: DateTime(2026, 1, 1),
            endDate: DateTime(2026, 1, 31),
            priceMinorUnits: 500000,
          ),
        );

    await expectLater(
      database.delete(database.members).delete(
            database.members..where((table) => table.id.equals(memberId)),
          ),
      throwsA(anything),
    );
  });
}
