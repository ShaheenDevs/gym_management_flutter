import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_management_flutter/auth/auth_repository.dart';
import 'package:gym_management_flutter/auth/role_permissions.dart';
import 'package:gym_management_flutter/database/app_database.dart';

void main() {
  late AppDatabase database;
  late AuthRepository repository;

  setUp(() {
    database = AppDatabase.forTesting(NativeDatabase.memory());
    repository = AuthRepository(database);
  });

  tearDown(() async {
    await database.close();
  });

  test('starts with no account and creates one initial administrator',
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
  });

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

  test('logs in with correct password and rejects incorrect password',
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
  });
}
