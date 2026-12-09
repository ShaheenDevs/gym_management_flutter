import 'dart:convert';
import 'dart:isolate';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:drift/drift.dart';

import '../database/app_database.dart';
import 'auth_session_service.dart';
import 'role_permissions.dart';

class AuthRepository {
  AuthRepository(this._database);

  final AppDatabase _database;

  Future<bool> hasAccounts() async {
    final count = await _database.customSelect(
      'SELECT COUNT(*) AS value FROM user_accounts',
    ).getSingle();
    return count.read<int>('value') > 0;
  }

  Future<AuthenticatedUser> createInitialAdmin({
    required String username,
    required String displayName,
    required String password,
  }) async {
    if (await hasAccounts()) {
      throw StateError('An administrator account has already been created.');
    }
    _validateCredentials(username, displayName, password);

    final normalizedUsername = username.trim().toLowerCase();
    final salt = _createSalt();
    final hash = await Isolate.run(() => _derivePasswordHash(password, salt));
    final id = await _database.into(_database.userAccounts).insert(
          UserAccountsCompanion.insert(
            username: normalizedUsername,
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

  Future<AuthenticatedUser?> login({
    required String username,
    required String password,
  }) async {
    final normalizedUsername = username.trim().toLowerCase();
    if (normalizedUsername.isEmpty || password.isEmpty) return null;

    final account = await (_database.select(_database.userAccounts)
          ..where((row) =>
              row.username.equals(normalizedUsername) &
              row.isActive.equals(true)))
        .getSingleOrNull();
    if (account == null) return null;

    final candidate = await Isolate.run(
      () => _derivePasswordHash(password, account.passwordSalt),
    );
    if (!_constantTimeEquals(candidate, account.passwordHash)) return null;

    return AuthenticatedUser(
      id: account.id,
      username: account.username,
      displayName: account.displayName,
      role: RolePermissions.parse(account.role),
    );
  }

  void _validateCredentials(
    String username,
    String displayName,
    String password,
  ) {
    if (username.trim().length < 3) {
      throw ArgumentError('Username must contain at least 3 characters.');
    }
    if (displayName.trim().isEmpty) {
      throw ArgumentError('Display name is required.');
    }
    if (password.length < 8) {
      throw ArgumentError('Password must contain at least 8 characters.');
    }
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
      difference |= (i < a.length ? a[i] : 0) ^
          (i < b.length ? b[i] : 0);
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
