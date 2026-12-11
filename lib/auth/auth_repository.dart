import 'dart:convert';
import 'dart:isolate';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:drift/drift.dart';

import '../database/app_database.dart';
import 'auth_session_service.dart';
import 'role_permissions.dart';

class ManagedAccount {
  const ManagedAccount({
    required this.id,
    required this.username,
    required this.displayName,
    required this.email,
    required this.role,
    required this.isActive,
  });

  final int id;
  final String username;
  final String displayName;
  final String? email;
  final UserRole role;
  final bool isActive;
}

class AuthRepository {
  AuthRepository(this._database);

  final AppDatabase _database;

  Future<bool> hasAccounts() async {
    final count = await _database
        .customSelect('SELECT COUNT(*) AS value FROM user_accounts')
        .getSingle();
    return count.read<int>('value') > 0;
  }

  Future<AuthenticatedUser> createInitialAdmin({
    required String username,
    required String displayName,
    required String password,
    String? email,
  }) async {
    if (await hasAccounts()) {
      throw StateError('An administrator account has already been created.');
    }
    _validateCredentials(username, displayName, password, email: email);

    final normalizedUsername = username.trim().toLowerCase();
    final normalizedEmail = _normalizeEmail(email);
    if (normalizedEmail != null && await isEmailRegistered(normalizedEmail)) {
      throw ArgumentError('This email is already assigned to another account.');
    }
    final salt = _createSalt();
    final hash = await Isolate.run(() => _derivePasswordHash(password, salt));
    final id = await _database
        .into(_database.userAccounts)
        .insert(
          UserAccountsCompanion.insert(
            username: normalizedUsername,
            email: Value(normalizedEmail),
            isSignedIn: const Value(true),
            displayName: displayName.trim(),
            passwordHash: hash,
            passwordSalt: salt,
            role: const Value('admin'),
          ),
        );

    return AuthenticatedUser(
      id: id,
      username: normalizedUsername,
      displayName: displayName.trim(),
      role: UserRole.admin,
    );
  }

  Future<List<ManagedAccount>> listAccounts() async {
    final rows = await (_database.select(
      _database.userAccounts,
    )..orderBy([(row) => OrderingTerm.asc(row.username)])).get();
    return rows
        .map(
          (row) => ManagedAccount(
            id: row.id,
            username: row.username,
            displayName: row.displayName,
            email: row.email,
            role: RolePermissions.parse(row.role),
            isActive: row.isActive,
          ),
        )
        .toList(growable: false);
  }

  Future<void> createAccount({
    required AuthenticatedUser actor,
    required String username,
    required String displayName,
    required String password,
    required UserRole role,
    String? email,
  }) async {
    if (actor.role != UserRole.admin) {
      throw StateError('Only an administrator can create user accounts.');
    }
    if (role == UserRole.admin) {
      throw ArgumentError('Additional administrator accounts are disabled.');
    }
    _validateCredentials(username, displayName, password, email: email);
    final normalizedUsername = username.trim().toLowerCase();
    final normalizedEmail = _normalizeEmail(email);
    if (normalizedEmail != null && await isEmailRegistered(normalizedEmail)) {
      throw ArgumentError('This email is already assigned to another account.');
    }
    final salt = _createSalt();
    final hash = await Isolate.run(() => _derivePasswordHash(password, salt));
    await _database
        .into(_database.userAccounts)
        .insert(
          UserAccountsCompanion.insert(
            username: normalizedUsername,
            email: Value(normalizedEmail),
            displayName: displayName.trim(),
            passwordHash: hash,
            passwordSalt: salt,
            role: Value(role.name),
          ),
        );
  }

  Future<AuthenticatedUser?> login({
    required String username,
    required String password,
  }) async {
    final identifier = username.trim().toLowerCase();
    if (identifier.isEmpty || password.isEmpty) return null;

    final account = await (_database.select(_database.userAccounts)..where(
      (row) =>
          (row.username.equals(identifier) | row.email.equals(identifier)) &
          row.isActive.equals(true),
    )).getSingleOrNull();
    if (account == null) return null;

    final candidate = await Isolate.run(
      () => _derivePasswordHash(password, account.passwordSalt),
    );
    if (!_constantTimeEquals(candidate, account.passwordHash)) return null;

    await _database.transaction(() async {
      await (_database.update(_database.userAccounts)).write(
        const UserAccountsCompanion(isSignedIn: Value(false)),
      );
      await (_database.update(_database.userAccounts)
            ..where((row) => row.id.equals(account.id)))
          .write(const UserAccountsCompanion(isSignedIn: Value(true)));
    });

    return AuthenticatedUser(
      id: account.id,
      username: account.username,
      displayName: account.displayName,
      role: RolePermissions.parse(account.role),
    );
  }

  Future<void> updateAccountEmail({
    required AuthenticatedUser actor,
    required int targetAccountId,
    required String email,
  }) async {
    if (actor.role != UserRole.admin) {
      throw StateError('Only an administrator can manage account emails.');
    }
    final normalizedEmail = _normalizeEmail(email);
    if (normalizedEmail != null &&
        !RegExp(r'^[^\\s@]+@[^\\s@]+\\.[^\\s@]+
    final normalized = _normalizeEmail(email);
    if (normalized == null) return false;
    final account = await (_database.select(_database.userAccounts)..where(
      (row) => row.email.equals(normalized),
    )).getSingleOrNull();
    return account != null;
  }

  Future<AuthenticatedUser?> restoreSession() async {
    final account =
        await (_database.select(_database.userAccounts)..where(
              (row) => row.isSignedIn.equals(true) & row.isActive.equals(true),
            ))
            .getSingleOrNull();
    if (account == null) return null;
    return AuthenticatedUser(
      id: account.id,
      username: account.username,
      displayName: account.displayName,
      role: RolePermissions.parse(account.role),
    );
  }

  Future<void> logout() async {
    await (_database.update(_database.userAccounts)).write(
      const UserAccountsCompanion(isSignedIn: Value(false)),
    );
  }

  void _validateCredentials(
    String username,
    String displayName,
    String password, {
    String? email,
  }) {
    if (username.trim().length < 3) {
      throw ArgumentError('Username must contain at least 3 characters.');
    }
    if (displayName.trim().isEmpty) {
      throw ArgumentError('Display name is required.');
    }
    if (password.length < 8) {
      throw ArgumentError('Password must contain at least 8 characters.');
    }
    final normalizedEmail = _normalizeEmail(email);
    if (normalizedEmail != null &&
        !RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(normalizedEmail)) {
      throw ArgumentError('Enter a valid email address.');
    }
  }

  String? _normalizeEmail(String? email) {
    final value = email?.trim().toLowerCase();
    return value == null || value.isEmpty ? null : value;
  }

  String _createSalt() {
    final random = Random.secure();
    final bytes = List<int>.generate(16, (_) => random.nextInt(256));
    return base64UrlEncode(bytes);
  }

  bool _constantTimeEquals(String left, String right) {
    final a = utf8.encode(left);
    final b = utf8.encode(right);
    var difference = a.length ^ b.length;
    final length = max(a.length, b.length);
    for (var i = 0; i < length; i++) {
      difference |= (i < a.length ? a[i] : 0) ^ (i < b.length ? b[i] : 0);
    }
    return difference == 0;
  }
}

String _derivePasswordHash(String password, String salt) {
  const iterations = 120000;
  const derivedLength = 32;
  final passwordBytes = utf8.encode(password);
  final saltBytes = base64Url.decode(salt);
  final block = Uint8List(saltBytes.length + 4);
  block.setRange(0, saltBytes.length, saltBytes);
  block[block.length - 1] = 1;

  final hmac = Hmac(sha256, passwordBytes);
  var u = hmac.convert(block).bytes;
  final output = Uint8List.fromList(u);
  for (var iteration = 1; iteration < iterations; iteration++) {
    u = hmac.convert(u).bytes;
    for (var index = 0; index < output.length; index++) {
      output[index] ^= u[index];
    }
  }
  return base64UrlEncode(output.sublist(0, derivedLength));
}
).hasMatch(normalizedEmail)) {
      throw ArgumentError('Enter a valid email address.');
    }
    if (normalizedEmail != null) {
      final existing = await (_database.select(_database.userAccounts)..where(
        (row) => row.email.equals(normalizedEmail),
      )).getSingleOrNull();
      if (existing != null && existing.id != targetAccountId) {
        throw ArgumentError('This email is already assigned to another account.');
      }
    }
    await (_database.update(_database.userAccounts)
          ..where((row) => row.id.equals(targetAccountId)))
        .write(UserAccountsCompanion(email: Value(normalizedEmail)));
  }

  Future<bool> isEmailRegistered(String email) async {
    final normalized = _normalizeEmail(email);
    if (normalized == null) return false;
    final account = await (_database.select(_database.userAccounts)..where(
      (row) => row.email.equals(normalized),
    )).getSingleOrNull();
    return account != null;
  }

  Future<AuthenticatedUser?> restoreSession() async {
    final account =
        await (_database.select(_database.userAccounts)..where(
              (row) => row.isSignedIn.equals(true) & row.isActive.equals(true),
            ))
            .getSingleOrNull();
    if (account == null) return null;
    return AuthenticatedUser(
      id: account.id,
      username: account.username,
      displayName: account.displayName,
      role: RolePermissions.parse(account.role),
    );
  }

  Future<void> logout() async {
    await (_database.update(_database.userAccounts)).write(
      const UserAccountsCompanion(isSignedIn: Value(false)),
    );
  }

  void _validateCredentials(
    String username,
    String displayName,
    String password, {
    String? email,
  }) {
    if (username.trim().length < 3) {
      throw ArgumentError('Username must contain at least 3 characters.');
    }
    if (displayName.trim().isEmpty) {
      throw ArgumentError('Display name is required.');
    }
    if (password.length < 8) {
      throw ArgumentError('Password must contain at least 8 characters.');
    }
    final normalizedEmail = _normalizeEmail(email);
    if (normalizedEmail != null &&
        !RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(normalizedEmail)) {
      throw ArgumentError('Enter a valid email address.');
    }
  }

  String? _normalizeEmail(String? email) {
    final value = email?.trim().toLowerCase();
    return value == null || value.isEmpty ? null : value;
  }

  String _createSalt() {
    final random = Random.secure();
    final bytes = List<int>.generate(16, (_) => random.nextInt(256));
    return base64UrlEncode(bytes);
  }

  bool _constantTimeEquals(String left, String right) {
    final a = utf8.encode(left);
    final b = utf8.encode(right);
    var difference = a.length ^ b.length;
    final length = max(a.length, b.length);
    for (var i = 0; i < length; i++) {
      difference |= (i < a.length ? a[i] : 0) ^ (i < b.length ? b[i] : 0);
    }
    return difference == 0;
  }
}

String _derivePasswordHash(String password, String salt) {
  const iterations = 120000;
  const derivedLength = 32;
  final passwordBytes = utf8.encode(password);
  final saltBytes = base64Url.decode(salt);
  final block = Uint8List(saltBytes.length + 4);
  block.setRange(0, saltBytes.length, saltBytes);
  block[block.length - 1] = 1;

  final hmac = Hmac(sha256, passwordBytes);
  var u = hmac.convert(block).bytes;
  final output = Uint8List.fromList(u);
  for (var iteration = 1; iteration < iterations; iteration++) {
    u = hmac.convert(u).bytes;
    for (var index = 0; index < output.length; index++) {
      output[index] ^= u[index];
    }
  }
  return base64UrlEncode(output.sublist(0, derivedLength));
}
