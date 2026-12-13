import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_management_flutter/auth/auth_repository.dart';
import 'package:gym_management_flutter/auth/role_permissions.dart';
import 'package:gym_management_flutter/database/app_database.dart';

void main() {
  late AppDatabase database;
  late AuthRepository repository;
  late DateTime now;

  setUp(() {
    database = AppDatabase.forTesting(NativeDatabase.memory());
    now = DateTime(2026, 12, 12, 12);
    repository = AuthRepository(database, clock: () => now);
  });

  tearDown(() async {
    await database.close();
  });

  test(
    'starts with no account and creates one initial administrator',
    () async {
      expect(await repository.hasAccounts(), isFalse);

      final user = await repository.createInitialAdmin(
        username: '  GYMADMIN ',
        displayName: 'Gym Owner',
        password: 'StrongPass123',
      );

      expect(user.username, 'gymadmin');
      expect(user.displayName, 'Gym Owner');
      expect(user.role, UserRole.admin);
      expect(await repository.hasAccounts(), isTrue);
    },
  );

  test('rejects a second first-admin registration', () async {
    await repository.createInitialAdmin(
      username: 'owner',
      displayName: 'Owner',
      password: 'StrongPass123',
    );

    await expectLater(
      repository.createInitialAdmin(
        username: 'another',
        displayName: 'Another Owner',
        password: 'StrongPass123',
      ),
      throwsA(isA<StateError>()),
    );
  });

  test(
    'logs in with correct password and rejects incorrect password',
    () async {
      await repository.createInitialAdmin(
        username: 'owner',
        displayName: 'Owner',
        password: 'StrongPass123',
      );

      final valid = await repository.login(
        username: 'OWNER',
        password: 'StrongPass123',
      );
      final invalid = await repository.login(
        username: 'owner',
        password: 'WrongPass123',
      );

      expect(valid?.role, UserRole.admin);
      expect(invalid, isNull);
    },
  );

  test(
    'accepts spaced usernames and supports email login and saved sessions',
    () async {
      await repository.createInitialAdmin(
        username: 'Gym Owner',
        displayName: 'Gym Owner',
        email: 'Owner@Example.com',
        password: 'StrongPass123',
      );

      final byUsername = await repository.login(
        username: 'GYM OWNER',
        password: 'StrongPass123',
      );
      expect(byUsername?.username, 'gym owner');

      final byEmail = await repository.login(
        username: 'OWNER@example.com',
        password: 'StrongPass123',
      );
      expect(byEmail?.username, 'gym owner');
      expect(await repository.isEmailRegistered('owner@example.com'), isTrue);
      expect(
        await repository.isEmailRegistered('missing@example.com'),
        isFalse,
      );

      final restored = await repository.restoreSession();
      expect(restored?.username, 'gym owner');

      await repository.logout();
      expect(await repository.restoreSession(), isNull);
    },
  );

  test('administrator can review and revoke another account session', () async {
    final admin = await repository.createInitialAdmin(
      username: 'owner',
      displayName: 'Owner',
      password: 'StrongPass123',
    );
    await repository.createAccount(
      actor: admin,
      username: 'front desk',
      displayName: 'Front Desk',
      password: 'StaffPass123',
      role: UserRole.staff,
    );
    final staff = await repository.login(
      username: 'front desk',
      password: 'StaffPass123',
    );
    expect(staff, isNotNull);

    final sessions = await repository.listActiveSessions(actor: admin);
    expect(sessions, hasLength(1));
    expect(sessions.single.username, 'front desk');

    await repository.forceSignOut(actor: admin, targetAccountId: staff!.id);
    expect(await repository.restoreSession(), isNull);
    expect(
      await repository.login(username: 'front desk', password: 'StaffPass123'),
      isNotNull,
    );

    final events = await repository.listSecurityActivity(actor: admin);
    expect(events.any((event) => event.eventType == 'session_revoked'), isTrue);
  });

  test(
    'non-admin cannot review or revoke sessions and admin cannot revoke self',
    () async {
      final admin = await repository.createInitialAdmin(
        username: 'owner',
        displayName: 'Owner',
        password: 'StrongPass123',
      );
      await repository.createAccount(
        actor: admin,
        username: 'manager',
        displayName: 'Manager',
        password: 'ManagerPass123',
        role: UserRole.manager,
      );
      final manager = await repository.login(
        username: 'manager',
        password: 'ManagerPass123',
      );
      expect(manager, isNotNull);
      await expectLater(
        repository.listActiveSessions(actor: manager!),
        throwsA(isA<StateError>()),
      );
      await expectLater(
        repository.forceSignOut(actor: manager, targetAccountId: admin.id),
        throwsA(isA<StateError>()),
      );
      await expectLater(
        repository.forceSignOut(actor: admin, targetAccountId: admin.id),
        throwsA(isA<StateError>()),
      );
    },
  );

  test(
    'administrator can review locked accounts and clear a lockout',
    () async {
      final admin = await repository.createInitialAdmin(
        username: 'owner',
        displayName: 'Owner',
        password: 'StrongPass123',
      );
      await repository.createAccount(
        actor: admin,
        username: 'trainer',
        displayName: 'Trainer',
        password: 'TrainerPass123',
        role: UserRole.staff,
      );
      final trainer = (await repository.listAccounts()).singleWhere(
        (account) => account.username == 'trainer',
      );
      for (
        var attempt = 0;
        attempt < AuthRepository.maxFailedLoginAttempts;
        attempt++
      ) {
        expect(
          await repository.login(username: 'trainer', password: 'WrongPass123'),
          isNull,
        );
      }
      final statuses = await repository.listAccountSecurityStatus(actor: admin);
      final locked = statuses.singleWhere(
        (entry) => entry.accountId == trainer.id,
      );
      expect(locked.failedAttempts, AuthRepository.maxFailedLoginAttempts);
      expect(locked.lockedUntil, isNotNull);

      await repository.unlockAccount(actor: admin, targetAccountId: trainer.id);
      final cleared = (await repository.listAccountSecurityStatus(
        actor: admin,
      )).singleWhere((entry) => entry.accountId == trainer.id);
      expect(cleared.failedAttempts, 0);
      expect(cleared.lockedUntil, isNull);
      expect(
        await repository.login(username: 'trainer', password: 'TrainerPass123'),
        isNotNull,
      );
      final events = await repository.listSecurityActivity(actor: admin);
      expect(
        events.map((event) => event.eventType),
        contains('account_unlocked'),
      );
    },
  );

  test('only administrators can review or clear account lockouts', () async {
    final admin = await repository.createInitialAdmin(
      username: 'owner',
      displayName: 'Owner',
      password: 'StrongPass123',
    );
    await repository.createAccount(
      actor: admin,
      username: 'manager',
      displayName: 'Manager',
      password: 'ManagerPass123',
      role: UserRole.manager,
    );
    final manager = await repository.login(
      username: 'manager',
      password: 'ManagerPass123',
    );
    await expectLater(
      repository.listAccountSecurityStatus(actor: manager!),
      throwsA(isA<StateError>()),
    );
    await expectLater(
      repository.unlockAccount(actor: manager, targetAccountId: admin.id),
      throwsA(isA<StateError>()),
    );
    await expectLater(
      repository.unlockAccount(actor: admin, targetAccountId: admin.id),
      throwsA(isA<StateError>()),
    );
  });

  test(
    'exports security activity as correctly escaped CSV for administrators',
    () async {
      final admin = await repository.createInitialAdmin(
        username: 'owner',
        displayName: 'Owner',
        password: 'StrongPass123',
      );
      await database
          .into(database.securityActivityLogs)
          .insert(
            SecurityActivityLogsCompanion.insert(
              username: 'bad,"user',
              eventType: 'login_failed',
              details: const Value('wrong, "password"'),
              occurredAt: Value(now),
            ),
          );

      final csv = await repository.exportSecurityActivityCsv(actor: admin);
      expect(csv, contains('id,username,event_type,details,occurred_at_utc'));
      expect(csv, contains('"bad,""user"'));
      expect(csv, contains('"wrong, ""password"""'));
      expect(csv, contains(now.toUtc().toIso8601String()));
    },
  );

  test(
    'purges only audit events older than retention and records cleanup',
    () async {
      final admin = await repository.createInitialAdmin(
        username: 'owner',
        displayName: 'Owner',
        password: 'StrongPass123',
      );
      await database
          .into(database.securityActivityLogs)
          .insert(
            SecurityActivityLogsCompanion.insert(
              username: 'old-user',
              eventType: 'login_failed',
              occurredAt: Value(now.subtract(const Duration(days: 31))),
            ),
          );
      await database
          .into(database.securityActivityLogs)
          .insert(
            SecurityActivityLogsCompanion.insert(
              username: 'recent-user',
              eventType: 'login_succeeded',
              occurredAt: Value(now.subtract(const Duration(days: 2))),
            ),
          );

      final deleted = await repository.purgeSecurityActivity(
        actor: admin,
        retentionDays: 30,
      );
      expect(deleted, 1);
      final remaining = await database
          .select(database.securityActivityLogs)
          .get();
      expect(remaining.map((row) => row.username), contains('recent-user'));
      expect(
        remaining.map((row) => row.eventType),
        contains('security_logs_pruned'),
      );
      expect(remaining.map((row) => row.username), isNot(contains('old-user')));
    },
  );

  test('non-admin cannot export or purge security activity', () async {
    final admin = await repository.createInitialAdmin(
      username: 'owner',
      displayName: 'Owner',
      password: 'StrongPass123',
    );
    await repository.createAccount(
      actor: admin,
      username: 'manager',
      displayName: 'Manager',
      password: 'ManagerPass123',
      role: UserRole.manager,
    );
    final manager = await repository.login(
      username: 'manager',
      password: 'ManagerPass123',
    );
    await expectLater(
      repository.exportSecurityActivityCsv(actor: manager!),
      throwsA(isA<StateError>()),
    );
    await expectLater(
      repository.purgeSecurityActivity(actor: manager, retentionDays: 30),
      throwsA(isA<StateError>()),
    );
  });

  test(
    'locks an account after five failed passwords and unlocks after 15 minutes',
    () async {
      final admin = await repository.createInitialAdmin(
        username: 'owner',
        displayName: 'Owner',
        password: 'StrongPass123',
      );

      for (var attempt = 0; attempt < 4; attempt++) {
        expect(
          await repository.login(username: 'owner', password: 'WrongPass123'),
          isNull,
        );
      }
      expect(await repository.getLoginLockoutRemaining('owner'), isNull);
      final accountAfterFourFailures = await (database.select(
        database.userAccounts,
      )..where((row) => row.id.equals(admin.id))).getSingle();
      expect(accountAfterFourFailures.failedLoginAttempts, 4);

      expect(
        await repository.login(username: 'owner', password: 'WrongPass123'),
        isNull,
      );
      expect(
        await repository.getLoginLockoutRemaining('owner'),
        AuthRepository.loginLockoutDuration,
      );
      expect(
        await repository.login(username: 'owner', password: 'StrongPass123'),
        isNull,
      );

      now = now.add(const Duration(minutes: 15));
      final unlocked = await repository.login(
        username: 'owner',
        password: 'StrongPass123',
      );
      expect(unlocked?.id, admin.id);

      final account = await (database.select(
        database.userAccounts,
      )..where((row) => row.id.equals(admin.id))).getSingle();
      expect(account.failedLoginAttempts, 0);
      expect(account.lockedUntil, isNull);
    },
  );

  test('restores only the most recently active persisted session', () async {
    final admin = await repository.createInitialAdmin(
      username: 'owner',
      displayName: 'Owner',
      password: 'StrongPass123',
    );
    await repository.createAccount(
      actor: admin,
      username: 'manager',
      displayName: 'Manager',
      password: 'ManagerPass123',
      role: UserRole.manager,
    );
    final manager = await (database.select(
      database.userAccounts,
    )..where((row) => row.username.equals('manager'))).getSingle();

    await (database.update(database.userAccounts)
          ..where((row) => row.id.equals(admin.id)))
        .write(UserAccountsCompanion(updatedAt: Value(now)));

    await (database.update(
      database.userAccounts,
    )..where((row) => row.id.equals(manager.id))).write(
      UserAccountsCompanion(
        isSignedIn: const Value(true),
        updatedAt: Value(now.add(const Duration(minutes: 1))),
      ),
    );

    final restored = await repository.restoreSession();
    expect(restored?.id, manager.id);

    final signedInAccounts = await (database.select(
      database.userAccounts,
    )..where((row) => row.isSignedIn.equals(true))).get();
    expect(signedInAccounts.map((account) => account.id), [manager.id]);
  });

  test(
    'admin can deactivate accounts and deactivation invalidates sessions',
    () async {
      final admin = await repository.createInitialAdmin(
        username: 'owner',
        displayName: 'Owner',
        password: 'StrongPass123',
      );
      await repository.createAccount(
        actor: admin,
        username: 'staff1',
        displayName: 'Front Desk',
        password: 'StaffPass123',
        role: UserRole.staff,
      );
      final staff = await repository.login(
        username: 'staff1',
        password: 'StaffPass123',
      );
      expect(staff, isNotNull);
      expect(await repository.restoreSession(), isNotNull);

      await repository.setAccountActive(
        actor: admin,
        targetAccountId: staff!.id,
        isActive: false,
      );
      expect(await repository.restoreSession(), isNull);
      expect(
        await repository.login(username: 'staff1', password: 'StaffPass123'),
        isNull,
      );

      await repository.setAccountActive(
        actor: admin,
        targetAccountId: staff.id,
        isActive: true,
      );
      expect(
        (await repository.login(
          username: 'staff1',
          password: 'StaffPass123',
        ))?.id,
        staff.id,
      );
    },
  );

  test('administrator cannot deactivate their own account', () async {
    final admin = await repository.createInitialAdmin(
      username: 'owner',
      displayName: 'Owner',
      password: 'StrongPass123',
    );

    await expectLater(
      repository.setAccountActive(
        actor: admin,
        targetAccountId: admin.id,
        isActive: false,
      ),
      throwsA(isA<StateError>()),
    );
    expect(await repository.restoreSession(), isNotNull);
  });

  test('administrator can assign email to an existing account', () async {
    final admin = await repository.createInitialAdmin(
      username: 'gym owner',
      displayName: 'Gym Owner',
      password: 'StrongPass123',
    );

    await repository.updateAccountEmail(
      actor: admin,
      targetAccountId: admin.id,
      email: 'owner@example.com',
    );

    final user = await repository.login(
      username: 'owner@example.com',
      password: 'StrongPass123',
    );
    expect(user?.id, admin.id);
  });

  test(
    're-verifies passwords and records sensitive-action audit events',
    () async {
      final admin = await repository.createInitialAdmin(
        username: 'owner',
        displayName: 'Owner',
        password: 'StrongPass123',
      );
      expect(
        await repository.verifyCurrentPassword(
          actor: admin,
          password: 'WrongPass123',
          action: 'restore database',
        ),
        isFalse,
      );
      expect(
        await repository.verifyCurrentPassword(
          actor: admin,
          password: 'StrongPass123',
          action: 'restore database',
        ),
        isTrue,
      );
      final events = await repository.listSecurityActivity(actor: admin);
      expect(
        events.map((event) => event.eventType),
        containsAll([
          'reauthentication_failed',
          'sensitive_action_reauthenticated',
        ]),
      );
    },
  );

  test(
    'users change their password only after current-password verification',
    () async {
      final admin = await repository.createInitialAdmin(
        username: 'owner',
        displayName: 'Owner',
        password: 'StrongPass123',
      );
      await expectLater(
        repository.changeOwnPassword(
          actor: admin,
          currentPassword: 'WrongPass123',
          newPassword: 'NewStrongPass123',
        ),
        throwsA(isA<StateError>()),
      );
      expect(
        await repository.login(username: 'owner', password: 'NewStrongPass123'),
        isNull,
      );
      await repository.changeOwnPassword(
        actor: admin,
        currentPassword: 'StrongPass123',
        newPassword: 'NewStrongPass123',
      );
      expect(
        (await repository.login(
          username: 'owner',
          password: 'NewStrongPass123',
        ))?.mustChangePassword,
        isFalse,
      );
      final events = await repository.listSecurityActivity(actor: admin);
      expect(
        events.map((event) => event.eventType),
        containsAll(['password_change_failed', 'password_changed']),
      );
    },
  );

  test(
    'administrator reset signs target out and forces a new password',
    () async {
      final admin = await repository.createInitialAdmin(
        username: 'owner',
        displayName: 'Owner',
        password: 'StrongPass123',
      );
      await repository.createAccount(
        actor: admin,
        username: 'trainer',
        displayName: 'Trainer',
        password: 'TrainerPass123',
        role: UserRole.staff,
      );
      final trainer = await repository.login(
        username: 'trainer',
        password: 'TrainerPass123',
      );
      expect(trainer?.mustChangePassword, isTrue);

      await repository.resetAccountPassword(
        actor: admin,
        targetAccountId: trainer!.id,
        newPassword: 'TempPass1234',
      );
      expect(await repository.restoreSession(), isNull);
      final resetLogin = await repository.login(
        username: 'trainer',
        password: 'TempPass1234',
      );
      expect(resetLogin?.mustChangePassword, isTrue);

      await repository.changeOwnPassword(
        actor: resetLogin!,
        currentPassword: 'TempPass1234',
        newPassword: 'PrivatePass123',
      );
      final nextLogin = await repository.login(
        username: 'trainer',
        password: 'PrivatePass123',
      );
      expect(nextLogin?.mustChangePassword, isFalse);
      final events = await repository.listSecurityActivity(actor: admin);
      expect(
        events.map((event) => event.eventType),
        contains('admin_password_reset'),
      );
    },
  );

  test(
    'non-admin cannot reset another account password and admin cannot reset self',
    () async {
      final admin = await repository.createInitialAdmin(
        username: 'owner',
        displayName: 'Owner',
        password: 'StrongPass123',
      );
      await repository.createAccount(
        actor: admin,
        username: 'manager',
        displayName: 'Manager',
        password: 'ManagerPass123',
        role: UserRole.manager,
      );
      final manager = await repository.login(
        username: 'manager',
        password: 'ManagerPass123',
      );
      await expectLater(
        repository.resetAccountPassword(
          actor: manager!,
          targetAccountId: admin.id,
          newPassword: 'ResetPass123',
        ),
        throwsA(isA<StateError>()),
      );
      await expectLater(
        repository.resetAccountPassword(
          actor: admin,
          targetAccountId: admin.id,
          newPassword: 'ResetPass123',
        ),
        throwsA(isA<StateError>()),
      );
    },
  );

  test('administrator can create manager and staff accounts', () async {
    final admin = await repository.createInitialAdmin(
      username: 'owner',
      displayName: 'Owner',
      password: 'StrongPass123',
    );

    await repository.createAccount(
      actor: admin,
      username: 'manager1',
      displayName: 'Gym Manager',
      password: 'ManagerPass123',
      role: UserRole.manager,
    );
    await repository.createAccount(
      actor: admin,
      username: 'staff1',
      displayName: 'Front Desk',
      password: 'StaffPass123',
      role: UserRole.staff,
    );

    final accounts = await repository.listAccounts();
    expect(accounts, hasLength(3));
    expect(accounts.map((account) => account.role), contains(UserRole.manager));
    expect(accounts.map((account) => account.role), contains(UserRole.staff));
    expect(
      accounts.every((account) => account.username != 'StrongPass123'),
      isTrue,
    );
  });

  test('non-admin cannot create users or create another admin', () async {
    final admin = await repository.createInitialAdmin(
      username: 'owner',
      displayName: 'Owner',
      password: 'StrongPass123',
    );
    await repository.createAccount(
      actor: admin,
      username: 'staff1',
      displayName: 'Front Desk',
      password: 'StaffPass123',
      role: UserRole.staff,
    );
    final staff = await repository.login(
      username: 'staff1',
      password: 'StaffPass123',
    );

    await expectLater(
      repository.createAccount(
        actor: staff!,
        username: 'staff2',
        displayName: 'Another Staff',
        password: 'StaffPass123',
        role: UserRole.staff,
      ),
      throwsA(isA<StateError>()),
    );
    await expectLater(
      repository.createAccount(
        actor: admin,
        username: 'admin2',
        displayName: 'Another Admin',
        password: 'AdminPass123',
        role: UserRole.admin,
      ),
      throwsA(isA<ArgumentError>()),
    );
  });

  test('requires a password with at least eight characters', () async {
    await expectLater(
      repository.createInitialAdmin(
        username: 'owner',
        displayName: 'Owner',
        password: 'short',
      ),
      throwsA(isA<ArgumentError>()),
    );
  });

  test('enforces role permission matrix', () {
    expect(
      RolePermissions.allows(UserRole.admin, AppPermission.manageUsers),
      isTrue,
    );
    expect(
      RolePermissions.allows(UserRole.manager, AppPermission.manageMembers),
      isTrue,
    );
    expect(
      RolePermissions.allows(
        UserRole.manager,
        AppPermission.manageMembershipPlans,
      ),
      isTrue,
    );
    expect(
      RolePermissions.allows(UserRole.manager, AppPermission.manageUsers),
      isFalse,
    );
    expect(
      RolePermissions.allows(UserRole.staff, AppPermission.markAttendance),
      isTrue,
    );
    expect(
      RolePermissions.allows(UserRole.staff, AppPermission.managePayments),
      isFalse,
    );
    expect(
      RolePermissions.allows(
        UserRole.staff,
        AppPermission.manageMembershipPlans,
      ),
      isFalse,
    );
  });

  test(
    'records successful, failed, locked, activation and sign-out events for admin review',
    () async {
      final admin = await repository.createInitialAdmin(
        username: 'owner',
        displayName: 'Owner',
        password: 'StrongPass123',
      );
      await repository.createAccount(
        actor: admin,
        username: 'staff1',
        displayName: 'Staff',
        password: 'StaffPass123',
        role: UserRole.staff,
      );
      await repository.login(username: 'staff1', password: 'StaffPass123');
      await repository.login(username: 'staff1', password: 'WrongPass123');
      for (var i = 0; i < 4; i++) {
        await repository.login(
          username: 'missing-user',
          password: 'WrongPass123',
        );
      }
      for (var i = 0; i < 5; i++) {
        await repository.login(username: 'staff1', password: 'WrongPass123');
      }
      await repository.setAccountActive(
        actor: admin,
        targetAccountId: 2,
        isActive: false,
      );
      await repository.setAccountActive(
        actor: admin,
        targetAccountId: 2,
        isActive: true,
      );
      await repository.login(username: 'owner', password: 'StrongPass123');
      await repository.logout();

      final events = await repository.listSecurityActivity(actor: admin);
      final types = events.map((event) => event.eventType).toList();
      expect(
        types,
        containsAll([
          'login_succeeded',
          'login_failed',
          'account_locked',
          'account_deactivated',
          'account_activated',
          'signed_out',
        ]),
      );
      expect(events.any((event) => event.username == 'missing-user'), isTrue);
      expect(events.first.occurredAt, isNotNull);
    },
  );

  test('security activity review is restricted to administrators', () async {
    final admin = await repository.createInitialAdmin(
      username: 'owner',
      displayName: 'Owner',
      password: 'StrongPass123',
    );
    await repository.createAccount(
      actor: admin,
      username: 'manager',
      displayName: 'Manager',
      password: 'ManagerPass123',
      role: UserRole.manager,
    );
    final manager = await repository.login(
      username: 'manager',
      password: 'ManagerPass123',
    );
    await expectLater(
      repository.listSecurityActivity(actor: manager!),
      throwsA(isA<StateError>()),
    );
  });

  test(
    'locks an idle session persistently and records the security event',
    () async {
      final admin = await repository.createInitialAdmin(
        username: 'owner',
        displayName: 'Owner',
        password: 'StrongPass123',
      );
      final signedIn = await repository.login(
        username: 'owner',
        password: 'StrongPass123',
      );
      expect(signedIn, isNotNull);
      expect(await repository.restoreSession(), isNotNull);

      await repository.lockSession(actor: signedIn!);

      expect(await repository.restoreSession(), isNull);
      final events = await repository.listSecurityActivity(actor: admin);
      expect(
        events.map((event) => event.eventType),
        contains('session_locked'),
      );
      final account = await (database.select(
        database.userAccounts,
      )..where((row) => row.id.equals(admin.id))).getSingle();
      expect(account.isSignedIn, isFalse);
    },
  );
}
