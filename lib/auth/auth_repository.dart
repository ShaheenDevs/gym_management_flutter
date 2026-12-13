import 'dart:convert';
import 'dart:isolate';
import 'dart:math';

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

class AccountSecurityStatus {
  const AccountSecurityStatus({
    required this.accountId,
    required this.username,
    required this.displayName,
    required this.isActive,
    required this.failedAttempts,
    required this.lockedUntil,
  });
  final int accountId;
  final String username;
  final String displayName;
  final bool isActive;
  final int failedAttempts;
  final DateTime? lockedUntil;
  bool get isLocked =>
      lockedUntil != null && lockedUntil!.isAfter(DateTime.now());
}

class ActiveSessionEntry {
  const ActiveSessionEntry({
    required this.accountId,
    required this.username,
    required this.displayName,
    required this.role,
    required this.signedInAt,
  });
  final int accountId;
  final String username;
  final String displayName;
  final UserRole role;
  final DateTime signedInAt;
}

class SecurityActivityEntry {
  const SecurityActivityEntry({
    required this.id,
    required this.username,
    required this.eventType,
    required this.details,
    required this.occurredAt,
  });
  final int id;
  final String username;
  final String eventType;
  final String? details;
  final DateTime occurredAt;
}

class AuthRepository {
  AuthRepository(this._database, {DateTime Function()? clock})
    : _clock = clock ?? DateTime.now;

  static const int maxFailedLoginAttempts = 5;
  static const Duration loginLockoutDuration = Duration(minutes: 15);

  final AppDatabase _database;
  final DateTime Function() _clock;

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
    final hash = await _derivePasswordHashInBackground(password, salt);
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
    final hash = await _derivePasswordHashInBackground(password, salt);
    await _database
        .into(_database.userAccounts)
        .insert(
          UserAccountsCompanion.insert(
            username: normalizedUsername,
            email: Value(normalizedEmail),
            displayName: displayName.trim(),
            passwordHash: hash,
            passwordSalt: salt,
            mustChangePassword: const Value(true),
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

    final account =
        await (_database.select(_database.userAccounts)..where(
              (row) =>
                  row.username.equals(identifier) |
                  row.email.equals(identifier),
            ))
            .getSingleOrNull();
    if (account == null) {
      await _recordActivity(
        accountId: null,
        username: identifier,
        eventType: 'login_failed',
        details: 'Unknown account identifier.',
      );
      return null;
    }
    if (!account.isActive) {
      await _recordActivity(
        accountId: account.id,
        username: account.username,
        eventType: 'login_failed',
        details: 'Inactive account sign-in rejected.',
      );
      return null;
    }

    final now = _clock();
    if (account.lockedUntil != null && account.lockedUntil!.isAfter(now)) {
      await _recordActivity(
        accountId: account.id,
        username: account.username,
        eventType: 'login_blocked',
        details: 'Account is temporarily locked.',
      );
      return null;
    }
    if (account.lockedUntil != null) {
      // An expired lockout starts a fresh attempt window. Do not reset
      // ordinary failed attempts before every retry, or the threshold
      // could never be reached.
      await (_database.update(
        _database.userAccounts,
      )..where((row) => row.id.equals(account.id))).write(
        const UserAccountsCompanion(
          failedLoginAttempts: Value(0),
          lockedUntil: Value(null),
        ),
      );
    }

    final candidate = await _derivePasswordHashInBackground(
      password,
      account.passwordSalt,
    );
    if (!_constantTimeEquals(candidate, account.passwordHash)) {
      await _database.transaction(() async {
        final latest = await (_database.select(
          _database.userAccounts,
        )..where((row) => row.id.equals(account.id))).getSingleOrNull();
        if (latest == null || !latest.isActive) return;
        final currentTime = _clock();
        if (latest.lockedUntil != null &&
            latest.lockedUntil!.isAfter(currentTime)) {
          return;
        }
        final attempts = latest.failedLoginAttempts + 1;
        final shouldLock = attempts >= maxFailedLoginAttempts;
        await (_database.update(
          _database.userAccounts,
        )..where((row) => row.id.equals(account.id))).write(
          UserAccountsCompanion(
            failedLoginAttempts: Value(attempts),
            lockedUntil: Value(
              shouldLock ? currentTime.add(loginLockoutDuration) : null,
            ),
          ),
        );
        await _recordActivity(
          accountId: account.id,
          username: account.username,
          eventType: shouldLock ? 'account_locked' : 'login_failed',
          details: shouldLock
              ? 'Locked for 15 minutes after $attempts failed attempts.'
              : 'Incorrect password. Attempt $attempts of $maxFailedLoginAttempts.',
        );
      });
      return null;
    }

    final signedIn = await _database.transaction(() async {
      final latest = await (_database.select(
        _database.userAccounts,
      )..where((row) => row.id.equals(account.id))).getSingleOrNull();
      final currentTime = _clock();
      if (latest == null ||
          !latest.isActive ||
          (latest.lockedUntil != null &&
              latest.lockedUntil!.isAfter(currentTime))) {
        return false;
      }
      await (_database.update(
        _database.userAccounts,
      )).write(const UserAccountsCompanion(isSignedIn: Value(false)));
      await (_database.update(
        _database.userAccounts,
      )..where((row) => row.id.equals(account.id))).write(
        UserAccountsCompanion(
          isSignedIn: const Value(true),
          failedLoginAttempts: const Value(0),
          lockedUntil: const Value(null),
          updatedAt: Value(currentTime),
        ),
      );
      return true;
    });
    if (!signedIn) return null;
    await _recordActivity(
      accountId: account.id,
      username: account.username,
      eventType: 'login_succeeded',
      details: 'Successful sign-in.',
    );

    return AuthenticatedUser(
      id: account.id,
      username: account.username,
      displayName: account.displayName,
      role: RolePermissions.parse(account.role),
      mustChangePassword: account.mustChangePassword,
    );
  }

  Future<Duration?> getLoginLockoutRemaining(String identifier) async {
    final normalized = identifier.trim().toLowerCase();
    if (normalized.isEmpty) return null;
    final account =
        await (_database.select(_database.userAccounts)..where(
              (row) =>
                  row.username.equals(normalized) |
                  row.email.equals(normalized),
            ))
            .getSingleOrNull();
    if (account == null || !account.isActive) return null;
    final lockedUntil = account.lockedUntil;
    if (lockedUntil == null) return null;
    final remaining = lockedUntil.difference(_clock());
    return remaining.isNegative || remaining == Duration.zero
        ? null
        : remaining;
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
        !RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(normalizedEmail)) {
      throw ArgumentError('Enter a valid email address.');
    }
    if (normalizedEmail != null) {
      final existing = await (_database.select(
        _database.userAccounts,
      )..where((row) => row.email.equals(normalizedEmail))).getSingleOrNull();
      if (existing != null && existing.id != targetAccountId) {
        throw ArgumentError(
          'This email is already assigned to another account.',
        );
      }
    }
    await (_database.update(_database.userAccounts)
          ..where((row) => row.id.equals(targetAccountId)))
        .write(UserAccountsCompanion(email: Value(normalizedEmail)));
  }

  Future<void> setAccountActive({
    required AuthenticatedUser actor,
    required int targetAccountId,
    required bool isActive,
  }) async {
    if (actor.role != UserRole.admin) {
      throw StateError('Only an administrator can manage user accounts.');
    }
    if (!isActive && actor.id == targetAccountId) {
      throw StateError('You cannot deactivate your own signed-in account.');
    }
    final target = await (_database.select(
      _database.userAccounts,
    )..where((row) => row.id.equals(targetAccountId))).getSingleOrNull();
    if (target == null) {
      throw StateError('The selected user account no longer exists.');
    }
    await (_database.update(
      _database.userAccounts,
    )..where((row) => row.id.equals(targetAccountId))).write(
      UserAccountsCompanion(
        isActive: Value(isActive),
        isSignedIn: isActive ? const Value.absent() : const Value(false),
        updatedAt: Value(_clock()),
      ),
    );
    await _recordActivity(
      accountId: target.id,
      username: target.username,
      eventType: isActive ? 'account_activated' : 'account_deactivated',
      details: 'Changed by ${actor.username}.',
    );
  }

  Future<bool> isEmailRegistered(String email) async {
    final normalized = _normalizeEmail(email);
    if (normalized == null) return false;
    final account = await (_database.select(
      _database.userAccounts,
    )..where((row) => row.email.equals(normalized))).getSingleOrNull();
    return account != null;
  }

  Future<AuthenticatedUser?> restoreSession() async {
    final accounts =
        await (_database.select(_database.userAccounts)
              ..where((row) => row.isSignedIn.equals(true))
              ..orderBy([(row) => OrderingTerm.desc(row.updatedAt)]))
            .get();
    final active = accounts.where((account) => account.isActive).toList();
    if (active.isEmpty) {
      if (accounts.isNotEmpty) await logout();
      return null;
    }
    final account = active.first;
    if (accounts.length > 1) {
      await _database.transaction(() async {
        await (_database.update(_database.userAccounts)..where(
              (row) =>
                  row.isSignedIn.equals(true) & row.id.isNotValue(account.id),
            ))
            .write(const UserAccountsCompanion(isSignedIn: Value(false)));
      });
    }
    return AuthenticatedUser(
      id: account.id,
      username: account.username,
      displayName: account.displayName,
      role: RolePermissions.parse(account.role),
      mustChangePassword: account.mustChangePassword,
    );
  }

  Future<void> lockSession({required AuthenticatedUser actor}) async {
    await (_database.update(_database.userAccounts)..where(
          (row) => row.id.equals(actor.id) & row.isSignedIn.equals(true),
        ))
        .write(
          UserAccountsCompanion(
            isSignedIn: const Value(false),
            updatedAt: Value(_clock()),
          ),
        );
    await _recordActivity(
      accountId: actor.id,
      username: actor.username,
      eventType: 'session_locked',
      details: 'Session locked after inactivity or app backgrounding.',
    );
  }

  Future<List<AccountSecurityStatus>> listAccountSecurityStatus({
    required AuthenticatedUser actor,
  }) async {
    if (actor.role != UserRole.admin) {
      throw StateError('Only an administrator can review account security.');
    }
    final rows =
        await (_database.select(_database.userAccounts)..orderBy([
              (row) => OrderingTerm.desc(row.failedLoginAttempts),
              (row) => OrderingTerm.asc(row.username),
            ]))
            .get();
    return rows
        .map(
          (row) => AccountSecurityStatus(
            accountId: row.id,
            username: row.username,
            displayName: row.displayName,
            isActive: row.isActive,
            failedAttempts: row.failedLoginAttempts,
            lockedUntil: row.lockedUntil,
          ),
        )
        .toList(growable: false);
  }

  Future<void> unlockAccount({
    required AuthenticatedUser actor,
    required int targetAccountId,
  }) async {
    if (actor.role != UserRole.admin) {
      throw StateError('Only an administrator can unlock accounts.');
    }
    if (actor.id == targetAccountId) {
      throw StateError('You cannot unlock your own account while signed in.');
    }
    final target = await (_database.select(
      _database.userAccounts,
    )..where((row) => row.id.equals(targetAccountId))).getSingleOrNull();
    if (target == null) {
      throw StateError('The selected account no longer exists.');
    }
    await (_database.update(
      _database.userAccounts,
    )..where((row) => row.id.equals(targetAccountId))).write(
      UserAccountsCompanion(
        failedLoginAttempts: const Value(0),
        lockedUntil: const Value(null),
        updatedAt: Value(_clock()),
      ),
    );
    await _recordActivity(
      accountId: target.id,
      username: target.username,
      eventType: 'account_unlocked',
      details: 'Lockout cleared by administrator ${actor.username}.',
    );
  }

  Future<List<ActiveSessionEntry>> listActiveSessions({
    required AuthenticatedUser actor,
  }) async {
    if (actor.role != UserRole.admin) {
      throw StateError('Only an administrator can review active sessions.');
    }
    final rows =
        await (_database.select(_database.userAccounts)
              ..where(
                (row) =>
                    row.isSignedIn.equals(true) & row.isActive.equals(true),
              )
              ..orderBy([(row) => OrderingTerm.desc(row.updatedAt)]))
            .get();
    return rows
        .map(
          (row) => ActiveSessionEntry(
            accountId: row.id,
            username: row.username,
            displayName: row.displayName,
            role: RolePermissions.parse(row.role),
            signedInAt: row.updatedAt,
          ),
        )
        .toList(growable: false);
  }

  Future<void> forceSignOut({
    required AuthenticatedUser actor,
    required int targetAccountId,
  }) async {
    if (actor.role != UserRole.admin) {
      throw StateError(
        'Only an administrator can end another account session.',
      );
    }
    if (actor.id == targetAccountId) {
      throw StateError('Use the normal sign-out action for your own session.');
    }
    final target = await (_database.select(
      _database.userAccounts,
    )..where((row) => row.id.equals(targetAccountId))).getSingleOrNull();
    if (target == null)
      throw StateError('The selected account no longer exists.');
    if (!target.isSignedIn) return;
    await (_database.update(
      _database.userAccounts,
    )..where((row) => row.id.equals(targetAccountId))).write(
      UserAccountsCompanion(
        isSignedIn: const Value(false),
        updatedAt: Value(_clock()),
      ),
    );
    await _recordActivity(
      accountId: target.id,
      username: target.username,
      eventType: 'session_revoked',
      details: 'Session ended by administrator ${actor.username}.',
    );
  }

  Future<bool> verifyCurrentPassword({
    required AuthenticatedUser actor,
    required String password,
    required String action,
  }) async {
    final account =
        await (_database.select(_database.userAccounts)..where(
              (row) => row.id.equals(actor.id) & row.isActive.equals(true),
            ))
            .getSingleOrNull();
    if (account == null) {
      throw StateError('The signed-in account is no longer available.');
    }
    final candidate = await _derivePasswordHashInBackground(
      password,
      account.passwordSalt,
    );
    final valid = _constantTimeEquals(candidate, account.passwordHash);
    await _recordActivity(
      accountId: actor.id,
      username: actor.username,
      eventType: valid
          ? 'sensitive_action_reauthenticated'
          : 'reauthentication_failed',
      details: valid
          ? 'Password re-verified before: $action.'
          : 'Password verification failed before: $action.',
    );
    return valid;
  }

  Future<void> changeOwnPassword({
    required AuthenticatedUser actor,
    required String currentPassword,
    required String newPassword,
  }) async {
    if (newPassword.length < 8) {
      throw ArgumentError('New password must contain at least 8 characters.');
    }
    final account = await (_database.select(
      _database.userAccounts,
    )..where((row) => row.id.equals(actor.id))).getSingleOrNull();
    if (account == null || !account.isActive) {
      throw StateError('The signed-in account is no longer available.');
    }
    final candidate = await _derivePasswordHashInBackground(
      currentPassword,
      account.passwordSalt,
    );
    if (!_constantTimeEquals(candidate, account.passwordHash)) {
      await _recordActivity(
        accountId: actor.id,
        username: actor.username,
        eventType: 'password_change_failed',
        details: 'Current password verification failed.',
      );
      throw StateError('Current password is incorrect.');
    }
    if (currentPassword == newPassword) {
      throw ArgumentError('Choose a password different from the current one.');
    }
    final salt = _createSalt();
    final hash = await _derivePasswordHashInBackground(newPassword, salt);
    await (_database.update(
      _database.userAccounts,
    )..where((row) => row.id.equals(actor.id))).write(
      UserAccountsCompanion(
        passwordHash: Value(hash),
        passwordSalt: Value(salt),
        mustChangePassword: const Value(false),
        updatedAt: Value(_clock()),
      ),
    );
    await _recordActivity(
      accountId: actor.id,
      username: actor.username,
      eventType: 'password_changed',
      details: 'Password changed by account owner.',
    );
  }

  Future<void> resetAccountPassword({
    required AuthenticatedUser actor,
    required int targetAccountId,
    required String newPassword,
  }) async {
    if (actor.role != UserRole.admin) {
      throw StateError('Only an administrator can reset account passwords.');
    }
    if (actor.id == targetAccountId) {
      throw StateError('Use Change My Password to update your own password.');
    }
    if (newPassword.length < 8) {
      throw ArgumentError(
        'Temporary password must contain at least 8 characters.',
      );
    }
    final target = await (_database.select(
      _database.userAccounts,
    )..where((row) => row.id.equals(targetAccountId))).getSingleOrNull();
    if (target == null) {
      throw StateError('The selected account no longer exists.');
    }
    final salt = _createSalt();
    final hash = await _derivePasswordHashInBackground(newPassword, salt);
    await (_database.update(
      _database.userAccounts,
    )..where((row) => row.id.equals(targetAccountId))).write(
      UserAccountsCompanion(
        passwordHash: Value(hash),
        passwordSalt: Value(salt),
        mustChangePassword: const Value(true),
        isSignedIn: const Value(false),
        updatedAt: Value(_clock()),
      ),
    );
    await _recordActivity(
      accountId: target.id,
      username: target.username,
      eventType: 'admin_password_reset',
      details:
          'Password reset by administrator ${actor.username}; change required at next sign-in.',
    );
  }

  Future<void> logout() async {
    final signedIn = await (_database.select(
      _database.userAccounts,
    )..where((row) => row.isSignedIn.equals(true))).get();
    for (final account in signedIn) {
      await _recordActivity(
        accountId: account.id,
        username: account.username,
        eventType: 'signed_out',
        details: 'User signed out.',
      );
    }
    await (_database.update(
      _database.userAccounts,
    )).write(const UserAccountsCompanion(isSignedIn: Value(false)));
  }

  Future<List<SecurityActivityEntry>> listSecurityActivity({
    required AuthenticatedUser actor,
    int limit = 200,
  }) async {
    if (actor.role != UserRole.admin) {
      throw StateError('Only an administrator can review security activity.');
    }
    final rows =
        await (_database.select(_database.securityActivityLogs)
              ..orderBy([
                (row) => OrderingTerm.desc(row.occurredAt),
                (row) => OrderingTerm.desc(row.id),
              ])
              ..limit(limit.clamp(1, 500).toInt()))
            .get();
    return rows
        .map(
          (row) => SecurityActivityEntry(
            id: row.id,
            username: row.username,
            eventType: row.eventType,
            details: row.details,
            occurredAt: row.occurredAt,
          ),
        )
        .toList(growable: false);
  }

  Future<String> exportSecurityActivityCsv({
    required AuthenticatedUser actor,
  }) async {
    if (actor.role != UserRole.admin) {
      throw StateError('Only an administrator can export security activity.');
    }
    await _recordActivity(
      accountId: actor.id,
      username: actor.username,
      eventType: 'security_logs_exported',
      details: 'Administrator exported the local security audit CSV.',
    );
    final rows =
        await (_database.select(_database.securityActivityLogs)..orderBy([
              (row) => OrderingTerm.asc(row.occurredAt),
              (row) => OrderingTerm.asc(row.id),
            ]))
            .get();
    String cell(Object? value) {
      final text = value?.toString() ?? '';
      return '"${text.replaceAll('"', '""')}"';
    }

    final output = StringBuffer()
      ..writeln('id,username,event_type,details,occurred_at_utc');
    for (final row in rows) {
      output.writeln(
        [
          row.id,
          cell(row.username),
          cell(row.eventType),
          cell(row.details),
          cell(row.occurredAt.toUtc().toIso8601String()),
        ].join(','),
      );
    }
    return output.toString();
  }

  Future<int> purgeSecurityActivity({
    required AuthenticatedUser actor,
    required int retentionDays,
  }) async {
    if (actor.role != UserRole.admin) {
      throw StateError(
        'Only an administrator can manage security log retention.',
      );
    }
    final days = retentionDays.clamp(30, 730).toInt();
    final cutoff = _clock().subtract(Duration(days: days));
    final deleted = await (_database.delete(
      _database.securityActivityLogs,
    )..where((row) => row.occurredAt.isSmallerThanValue(cutoff))).go();
    await _recordActivity(
      accountId: actor.id,
      username: actor.username,
      eventType: 'security_logs_pruned',
      details: 'Deleted $deleted audit event(s) older than $days days.',
    );
    return deleted;
  }

  Future<void> _recordActivity({
    required int? accountId,
    required String username,
    required String eventType,
    String? details,
  }) async {
    await _database
        .into(_database.securityActivityLogs)
        .insert(
          SecurityActivityLogsCompanion.insert(
            accountId: Value(accountId),
            username: username,
            eventType: eventType,
            details: Value(details),
            occurredAt: Value(_clock()),
          ),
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

Future<String> _derivePasswordHashInBackground(String password, String salt) {
  return Isolate.run(() => _derivePasswordHash(password, salt));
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
