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

  test('creates the complete version 19 schema on a fresh database', () async {
    final rows = await database
        .customSelect("SELECT name FROM sqlite_master WHERE type = 'table'")
        .get();
    final tableNames = rows.map((row) => row.read<String>('name')).toSet();

    expect(
      tableNames,
      containsAll({
        'user_accounts',
        'gym_settings',
        'dashboard_shortcut_preferences',
        'members',
        'membership_plans',
        'subscriptions',
        'invoices',
        'payments',
        'attendance_records',
        'refunds',
        'staff_profiles',
        'staff_schedules',
        'staff_salary_payments',
        'workout_plans',
        'workout_exercises',
        'diet_plans',
        'diet_meals',
        'member_fitness_plans',
        'fitness_progress_records',
        'expense_categories',
        'recurring_expense_templates',
        'expenses',
        'income_entries',
        'inventory_items',
        'inventory_movements',
        'gym_equipment',
        'equipment_maintenance',
        'local_notifications',
        'security_activity_logs',
      }),
    );

    final version = await database
        .customSelect('PRAGMA user_version')
        .getSingle();
    expect(version.read<int>('user_version'), 19);

    final accountColumns = await database
        .customSelect('PRAGMA table_info(user_accounts)')
        .get();
    final accountColumnNames = accountColumns
        .map((row) => row.read<String>('name'))
        .toSet();
    expect(
      accountColumnNames,
      containsAll({
        'email',
        'is_signed_in',
        'failed_login_attempts',
        'locked_until',
        'must_change_password',
      }),
    );
    final settingsColumns = await database
        .customSelect('PRAGMA table_info(gym_settings)')
        .get();
    expect(
      settingsColumns.map((row) => row.read<String>('name')),
      containsAll({
        'session_timeout_minutes',
        'security_log_retention_days',
        'theme_mode',
      }),
    );
  });

  test('upgrades a version 1 database and preserves existing data', () async {
    await database.close();

    final legacyExecutor = NativeDatabase.memory(
      setup: (sqlite) {
        sqlite.execute('''
          CREATE TABLE gym_settings (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            gym_name TEXT NOT NULL DEFAULT 'My Gym',
            phone TEXT,
            email TEXT,
            address TEXT,
            currency_code TEXT NOT NULL DEFAULT 'PKR',
            created_at INTEGER NOT NULL,
            updated_at INTEGER NOT NULL
          )
        ''');
        sqlite.execute(
          'CREATE TABLE members (id INTEGER PRIMARY KEY, member_code TEXT NOT NULL)',
        );
        sqlite.execute(
          "INSERT INTO members (id, member_code) VALUES (1, 'GYM-LEGACY-001')",
        );
        sqlite.execute('CREATE TABLE subscriptions (id INTEGER PRIMARY KEY)');
        sqlite.execute(
          'CREATE TABLE payments (id INTEGER PRIMARY KEY, member_id INTEGER, amount_minor_units INTEGER)',
        );
        sqlite.execute('PRAGMA user_version = 1');
      },
    );
    database = AppDatabase.forTesting(legacyExecutor);

    final version = await database
        .customSelect('PRAGMA user_version')
        .getSingle();
    expect(version.read<int>('user_version'), 19);

    final legacyMember = await database
        .customSelect('SELECT member_code FROM members WHERE id = 1')
        .getSingle();
    expect(legacyMember.read<String>('member_code'), 'GYM-LEGACY-001');

    final accountTable = await database
        .customSelect(
          "SELECT name FROM sqlite_master WHERE type = 'table' AND name = 'user_accounts'",
        )
        .getSingleOrNull();
    expect(accountTable, isNotNull);
  });

  test(
    'upgrades a version 10 database with the phase 9 operations tables',
    () async {
      await database.close();
      final legacyExecutor = NativeDatabase.memory(
        setup: (sqlite) {
          sqlite.execute('''
          CREATE TABLE gym_settings (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            gym_name TEXT NOT NULL DEFAULT 'My Gym',
            phone TEXT,
            email TEXT,
            address TEXT,
            currency_code TEXT NOT NULL DEFAULT 'PKR',
            created_at INTEGER NOT NULL,
            updated_at INTEGER NOT NULL
          )
        ''');
          sqlite.execute('''
            CREATE TABLE user_accounts (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              username TEXT NOT NULL UNIQUE,
              display_name TEXT NOT NULL,
              password_hash TEXT NOT NULL,
              password_salt TEXT NOT NULL,
              role TEXT NOT NULL DEFAULT 'staff',
              is_active INTEGER NOT NULL DEFAULT 1,
              created_at INTEGER NOT NULL,
              updated_at INTEGER NOT NULL
            )
          ''');
          sqlite.execute('PRAGMA user_version = 10');
        },
      );
      database = AppDatabase.forTesting(legacyExecutor);

      final version = await database
          .customSelect('PRAGMA user_version')
          .getSingle();
      expect(version.read<int>('user_version'), 19);
      final tables = await database
          .customSelect("SELECT name FROM sqlite_master WHERE type = 'table'")
          .get();
      final names = tables.map((row) => row.read<String>('name')).toSet();
      expect(
        names,
        containsAll({
          'gym_equipment',
          'equipment_maintenance',
          'local_notifications',
          'dashboard_shortcut_preferences',
        }),
      );
    },
  );

  test('upgrades version 13 account security columns', () async {
    await database.close();
    final legacyExecutor = NativeDatabase.memory(
      setup: (sqlite) {
        sqlite.execute('''
          CREATE TABLE gym_settings (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            gym_name TEXT NOT NULL DEFAULT 'My Gym',
            phone TEXT,
            email TEXT,
            address TEXT,
            currency_code TEXT NOT NULL DEFAULT 'PKR',
            created_at INTEGER NOT NULL,
            updated_at INTEGER NOT NULL
          )
        ''');
        sqlite.execute('''
          CREATE TABLE user_accounts (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            username TEXT NOT NULL UNIQUE,
            email TEXT,
            is_signed_in INTEGER NOT NULL DEFAULT 0,
            display_name TEXT NOT NULL,
            password_hash TEXT NOT NULL,
            password_salt TEXT NOT NULL,
            role TEXT NOT NULL DEFAULT 'staff',
            is_active INTEGER NOT NULL DEFAULT 1,
            created_at INTEGER NOT NULL,
            updated_at INTEGER NOT NULL
          )
        ''');
        sqlite.execute('''
          INSERT INTO user_accounts
            (username, display_name, password_hash, password_salt, role, created_at, updated_at)
          VALUES
            ('legacy-owner', 'Legacy Owner', 'hash', 'salt', 'admin', 1, 1)
        ''');
        sqlite.execute('PRAGMA user_version = 13');
      },
    );
    database = AppDatabase.forTesting(legacyExecutor);

    final version = await database
        .customSelect('PRAGMA user_version')
        .getSingle();
    expect(version.read<int>('user_version'), 19);

    final account = await (database.select(
      database.userAccounts,
    )..where((row) => row.username.equals('legacy-owner'))).getSingle();
    expect(account.failedLoginAttempts, 0);
    expect(account.lockedUntil, isNull);
  });

  test(
    'upgrades version 15 gym settings with default security preferences',
    () async {
      await database.close();
      final legacyExecutor = NativeDatabase.memory(
        setup: (sqlite) {
          sqlite.execute('''
          CREATE TABLE gym_settings (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            gym_name TEXT NOT NULL DEFAULT 'My Gym',
            phone TEXT,
            email TEXT,
            address TEXT,
            currency_code TEXT NOT NULL DEFAULT 'PKR',
            created_at INTEGER NOT NULL,
            updated_at INTEGER NOT NULL
          )
        ''');
          sqlite.execute(
            "INSERT INTO gym_settings (gym_name, currency_code, created_at, updated_at) VALUES ('Legacy Gym', 'PKR', 1, 1)",
          );
          sqlite.execute('''
          CREATE TABLE user_accounts (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            username TEXT NOT NULL UNIQUE,
            email TEXT,
            is_signed_in INTEGER NOT NULL DEFAULT 0,
            failed_login_attempts INTEGER NOT NULL DEFAULT 0,
            locked_until INTEGER,
            display_name TEXT NOT NULL,
            password_hash TEXT NOT NULL,
            password_salt TEXT NOT NULL,
            role TEXT NOT NULL DEFAULT 'staff',
            is_active INTEGER NOT NULL DEFAULT 1,
            created_at INTEGER NOT NULL,
            updated_at INTEGER NOT NULL
          )
        ''');
          sqlite.execute('PRAGMA user_version = 15');
        },
      );
      database = AppDatabase.forTesting(legacyExecutor);

      final settings = await database.select(database.gymSettings).getSingle();
      expect(settings.gymName, 'Legacy Gym');
      expect(settings.sessionTimeoutMinutes, 5);
      expect(settings.securityLogRetentionDays, 365);
      final version = await database
          .customSelect('PRAGMA user_version')
          .getSingle();
      expect(version.read<int>('user_version'), 19);
    },
  );

  test(
    'upgrades version 16 accounts with password-change flag disabled by default',
    () async {
      await database.close();
      final legacyExecutor = NativeDatabase.memory(
        setup: (sqlite) {
          sqlite.execute('''
          CREATE TABLE gym_settings (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            gym_name TEXT NOT NULL DEFAULT 'My Gym',
            phone TEXT,
            email TEXT,
            address TEXT,
            currency_code TEXT NOT NULL DEFAULT 'PKR',
            session_timeout_minutes INTEGER NOT NULL DEFAULT 5,
            created_at INTEGER NOT NULL,
            updated_at INTEGER NOT NULL
          )
        ''');
          sqlite.execute('''
          CREATE TABLE user_accounts (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            username TEXT NOT NULL UNIQUE,
            email TEXT,
            is_signed_in INTEGER NOT NULL DEFAULT 0,
            failed_login_attempts INTEGER NOT NULL DEFAULT 0,
            locked_until INTEGER,
            display_name TEXT NOT NULL,
            password_hash TEXT NOT NULL,
            password_salt TEXT NOT NULL,
            role TEXT NOT NULL DEFAULT 'staff',
            is_active INTEGER NOT NULL DEFAULT 1,
            created_at INTEGER NOT NULL,
            updated_at INTEGER NOT NULL
          )
        ''');
          sqlite.execute("""
          INSERT INTO user_accounts
            (username, display_name, password_hash, password_salt, role, created_at, updated_at)
          VALUES ('legacy-user', 'Legacy User', 'hash', 'salt', 'staff', 1, 1)
        """);
          sqlite.execute('PRAGMA user_version = 16');
        },
      );
      database = AppDatabase.forTesting(legacyExecutor);

      final account = await (database.select(
        database.userAccounts,
      )..where((row) => row.username.equals('legacy-user'))).getSingle();
      expect(account.mustChangePassword, isFalse);
      final version = await database
          .customSelect('PRAGMA user_version')
          .getSingle();
      expect(version.read<int>('user_version'), 19);
    },
  );

  test('upgrades version 17 gym settings with default audit retention', () async {
    await database.close();
    final legacyExecutor = NativeDatabase.memory(
      setup: (sqlite) {
        sqlite.execute('''
          CREATE TABLE gym_settings (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            gym_name TEXT NOT NULL DEFAULT 'My Gym',
            phone TEXT,
            email TEXT,
            address TEXT,
            currency_code TEXT NOT NULL DEFAULT 'PKR',
            session_timeout_minutes INTEGER NOT NULL DEFAULT 5,
            created_at INTEGER NOT NULL,
            updated_at INTEGER NOT NULL
          )
        ''');
        sqlite.execute(
          "INSERT INTO gym_settings (gym_name, currency_code, session_timeout_minutes, created_at, updated_at) VALUES ('Retention Gym', 'PKR', 10, 1, 1)",
        );
        sqlite.execute('PRAGMA user_version = 17');
      },
    );
    database = AppDatabase.forTesting(legacyExecutor);

    final settings = await database.select(database.gymSettings).getSingle();
    expect(settings.gymName, 'Retention Gym');
    expect(settings.sessionTimeoutMinutes, 10);
    expect(settings.securityLogRetentionDays, 365);
    final version = await database
        .customSelect('PRAGMA user_version')
        .getSingle();
    expect(version.read<int>('user_version'), 19);
  });

  test(
    'upgrades version 18 gym settings with the system theme default',
    () async {
      await database.close();
      final legacyExecutor = NativeDatabase.memory(
        setup: (sqlite) {
          sqlite.execute('''
          CREATE TABLE gym_settings (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            gym_name TEXT NOT NULL DEFAULT 'My Gym',
            phone TEXT,
            email TEXT,
            address TEXT,
            currency_code TEXT NOT NULL DEFAULT 'PKR',
            session_timeout_minutes INTEGER NOT NULL DEFAULT 5,
            security_log_retention_days INTEGER NOT NULL DEFAULT 365,
            created_at INTEGER NOT NULL,
            updated_at INTEGER NOT NULL
          )
        ''');
          sqlite.execute(
            "INSERT INTO gym_settings (gym_name, currency_code, created_at, updated_at) VALUES ('Existing Gym', 'PKR', 1, 1)",
          );
          sqlite.execute('PRAGMA user_version = 18');
        },
      );
      database = AppDatabase.forTesting(legacyExecutor);

      final settings = await database.select(database.gymSettings).getSingle();
      expect(settings.gymName, 'Existing Gym');
      expect(settings.themeMode, 'system');
      final version = await database
          .customSelect('PRAGMA user_version')
          .getSingle();
      expect(version.read<int>('user_version'), 19);
    },
  );

  test('enables SQLite foreign-key enforcement', () async {
    final result = await database
        .customSelect('PRAGMA foreign_keys')
        .getSingle();
    expect(result.read<int>('foreign_keys'), 1);
  });

  test('rejects a subscription with a missing member', () async {
    final planId = await database
        .into(database.membershipPlans)
        .insert(
          MembershipPlansCompanion.insert(
            name: 'Monthly',
            durationDays: 30,
            priceMinorUnits: 500000,
          ),
        );

    await expectLater(
      database
          .into(database.subscriptions)
          .insert(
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

  test('prevents deleting a member that has a subscription', () async {
    final memberId = await database
        .into(database.members)
        .insert(
          MembersCompanion.insert(
            memberCode: 'GYM-FK-001',
            fullName: 'Test Member',
            phone: '03000000000',
            registrationDate: DateTime(2026, 1, 1),
          ),
        );
    final planId = await database
        .into(database.membershipPlans)
        .insert(
          MembershipPlansCompanion.insert(
            name: 'Monthly',
            durationDays: 30,
            priceMinorUnits: 500000,
          ),
        );

    await database
        .into(database.subscriptions)
        .insert(
          SubscriptionsCompanion.insert(
            memberId: memberId,
            planId: planId,
            startDate: DateTime(2026, 1, 1),
            endDate: DateTime(2026, 1, 31),
            priceMinorUnits: 500000,
          ),
        );

    await expectLater(
      (database.delete(
        database.members,
      )..where((table) => table.id.equals(memberId))).go(),
      throwsA(anything),
    );
  });
}
