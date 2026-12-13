import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:crypto/crypto.dart' show sha256;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqlite3/sqlite3.dart';

abstract interface class DatabaseEncryptionKeyStore {
  Future<String?> readKey();
  Future<void> writeKey(String key);
  Future<void> deleteKey();
}

class SecureDatabaseEncryptionKeyStore implements DatabaseEncryptionKeyStore {
  SecureDatabaseEncryptionKeyStore({FlutterSecureStorage? storage})
    : _storage = storage ?? const FlutterSecureStorage();

  static const storageKey = 'gym_management_database_encryption_key_v1';
  final FlutterSecureStorage _storage;

  @override
  Future<String?> readKey() => _storage.read(key: storageKey);

  @override
  Future<void> writeKey(String key) =>
      _storage.write(key: storageKey, value: key);

  @override
  Future<void> deleteKey() => _storage.delete(key: storageKey);
}

/// Prepares the native database encryption key before Drift opens SQLite.
///
/// The key is kept in the platform secure-storage facility, never in the
/// SQLite database or application preferences. Existing plaintext databases
/// are copied, encrypted and verified before the original is replaced.
class DatabaseEncryptionService {
  DatabaseEncryptionService({
    DatabaseEncryptionKeyStore? keyStore,
    Future<Directory> Function()? directoryProvider,
  }) : _keyStore = keyStore ?? SecureDatabaseEncryptionKeyStore(),
       _directoryProvider =
           directoryProvider ?? getApplicationDocumentsDirectory;

  static const databaseFileName = 'gym_management.sqlite';
  final DatabaseEncryptionKeyStore _keyStore;
  final Future<Directory> Function() _directoryProvider;

  Future<String> initialize() async {
    final directory = await _directoryProvider();
    final databaseFile = File(p.join(directory.path, databaseFileName));
    final pendingRestore = File(
      p.join(directory.path, 'pending_restore.sqlite'),
    );
    final migrationBackup = File('${databaseFile.path}.plaintext-migration');
    final migrationTemporary = File('${databaseFile.path}.encrypted.tmp');
    var key = await _keyStore.readKey();

    // Recover if the process stopped during the atomic file swap.
    if (!await databaseFile.exists() && await migrationBackup.exists()) {
      if (key != null &&
          await migrationTemporary.exists() &&
          _canOpenEncryptedDatabase(migrationTemporary.path, key)) {
        await migrationTemporary.rename(databaseFile.path);
        await migrationBackup.delete();
      } else {
        await migrationBackup.rename(databaseFile.path);
      }
    } else if (await databaseFile.exists() &&
        key != null &&
        _canOpenEncryptedDatabase(databaseFile.path, key)) {
      if (await migrationBackup.exists()) await migrationBackup.delete();
      if (await migrationTemporary.exists()) await migrationTemporary.delete();
    }

    if (key == null && !await databaseFile.exists()) {
      final pendingMarker = File('${pendingRestore.path}.ready');
      if (await pendingRestore.exists() &&
          await pendingMarker.exists() &&
          !_canOpenPlaintextDatabase(pendingRestore.path)) {
        throw StateError(
          'The database encryption key is missing and the staged restore is '
          'not a readable plaintext database. The staged data was left untouched.',
        );
      }
      key = _generateKey();
      await _keyStore.writeKey(key);
      await _preparePendingRestore(pendingRestore, key);
      return key;
    }

    if (key == null) {
      key = _generateKey();
      // Persist the key first. If the process stops before migration, the
      // next launch sees the key and safely resumes from the plaintext file.
      await _keyStore.writeKey(key);
      try {
        await _encryptPlaintextDatabase(databaseFile, key);
      } catch (_) {
        await _keyStore.deleteKey();
        rethrow;
      }
      await _preparePendingRestore(pendingRestore, key);
      return key;
    }

    if (await databaseFile.exists() &&
        !_canOpenEncryptedDatabase(databaseFile.path, key)) {
      if (_canOpenPlaintextDatabase(databaseFile.path)) {
        await _encryptPlaintextDatabase(databaseFile, key);
      } else {
        throw StateError(
          'The gym database could not be unlocked with the secure key. '
          'No database files were deleted or replaced.',
        );
      }
    }
    await _preparePendingRestore(pendingRestore, key);
    return key;
  }

  Future<void> _preparePendingRestore(File pendingRestore, String key) async {
    final migrationBackup = File('${pendingRestore.path}.plaintext-migration');
    final migrationTemporary = File('${pendingRestore.path}.encrypted.tmp');
    if (!await pendingRestore.exists() && await migrationBackup.exists()) {
      if (await migrationTemporary.exists() &&
          _canOpenEncryptedDatabase(migrationTemporary.path, key)) {
        await migrationTemporary.rename(pendingRestore.path);
        await migrationBackup.delete();
      } else {
        await migrationBackup.rename(pendingRestore.path);
      }
    } else if (await pendingRestore.exists() &&
        _canOpenEncryptedDatabase(pendingRestore.path, key)) {
      if (await migrationBackup.exists()) await migrationBackup.delete();
      if (await migrationTemporary.exists()) await migrationTemporary.delete();
    }

    final marker = File('${pendingRestore.path}.ready');
    final manifestFile = File('${pendingRestore.path}.json');
    if (!await marker.exists() ||
        !await pendingRestore.exists() ||
        !await manifestFile.exists()) {
      return;
    }

    late final Map<String, dynamic> metadata;
    late final Map<String, dynamic> manifest;
    try {
      metadata =
          jsonDecode(await marker.readAsString()) as Map<String, dynamic>;
      manifest =
          jsonDecode(await manifestFile.readAsString()) as Map<String, dynamic>;
    } catch (_) {
      return;
    }
    if (manifest['format'] != 'gym-management-sqlite-backup' ||
        manifest['schemaVersion'] != metadata['schemaVersion']) {
      return;
    }

    if (_canOpenEncryptedDatabase(pendingRestore.path, key)) {
      // Complete metadata refresh if the process stopped after encrypting the
      // staged file but before updating its manifest and ready marker.
      final encryptedSize = await pendingRestore.length();
      final encryptedHash = await sha256.bind(pendingRestore.openRead()).first;
      manifest['fileSizeBytes'] = encryptedSize;
      manifest['sha256'] = encryptedHash.toString();
      metadata['fileSizeBytes'] = encryptedSize;
      metadata['sha256'] = encryptedHash.toString();
      await manifestFile.writeAsString(jsonEncode(manifest), flush: true);
      await marker.writeAsString(jsonEncode(metadata), flush: true);
      return;
    }

    if (!_canOpenPlaintextDatabase(pendingRestore.path)) return;
    final originalSize = await pendingRestore.length();
    final originalHash = await sha256.bind(pendingRestore.openRead()).first;
    if (metadata['fileSizeBytes'] != originalSize ||
        metadata['sha256'] != originalHash.toString() ||
        manifest['fileSizeBytes'] != originalSize ||
        manifest['sha256'] != originalHash.toString()) {
      return;
    }

    try {
      await _encryptPlaintextDatabase(pendingRestore, key);
    } catch (_) {
      // The normal application database is already protected. Leave an
      // unconvertible staged restore intact so startup can reject it without
      // preventing access to the current database.
      return;
    }
    final encryptedSize = await pendingRestore.length();
    final encryptedHash = await sha256.bind(pendingRestore.openRead()).first;
    manifest['fileSizeBytes'] = encryptedSize;
    manifest['sha256'] = encryptedHash.toString();
    metadata['fileSizeBytes'] = encryptedSize;
    metadata['sha256'] = encryptedHash.toString();
    await manifestFile.writeAsString(jsonEncode(manifest), flush: true);
    await marker.writeAsString(jsonEncode(metadata), flush: true);
  }

  String _generateKey() {
    final random = Random.secure();
    return List<int>.generate(
      32,
      (_) => random.nextInt(256),
    ).map((byte) => byte.toRadixString(16).padLeft(2, '0')).join();
  }

  String _escape(String value) => value.replaceAll("'", "''");

  bool _canOpenPlaintextDatabase(String path) {
    try {
      final db = sqlite3.open(path, mode: OpenMode.readOnly);
      try {
        final result = db.select('PRAGMA integrity_check');
        return result.isNotEmpty &&
            result.first.values.first.toString().toLowerCase() == 'ok';
      } finally {
        db.close();
      }
    } catch (_) {
      return false;
    }
  }

  bool _canOpenEncryptedDatabase(String path, String key) {
    try {
      final db = sqlite3.open(path, mode: OpenMode.readOnly);
      try {
        db.execute("PRAGMA cipher = 'sqlcipher'");
        db.execute('PRAGMA legacy = 4');
        db.execute('PRAGMA key = "x\'$key\'"');
        db.select('SELECT count(*) FROM sqlite_master');
        final result = db.select('PRAGMA integrity_check');
        return result.isNotEmpty &&
            result.first.values.first.toString().toLowerCase() == 'ok';
      } finally {
        db.close();
      }
    } catch (_) {
      return false;
    }
  }

  Future<void> _encryptPlaintextDatabase(File databaseFile, String key) async {
    final cipherCheck = sqlite3.open(':memory:');
    try {
      if (cipherCheck.select('PRAGMA cipher').isEmpty) {
        throw UnsupportedError(
          'Encrypted SQLite support is unavailable in this build.',
        );
      }
    } finally {
      cipherCheck.close();
    }

    if (!_canOpenPlaintextDatabase(databaseFile.path)) {
      throw StateError(
        'The existing database is not a readable plaintext SQLite database. '
        'It has been left untouched.',
      );
    }

    final temporary = File('${databaseFile.path}.encrypted.tmp');
    final migrationBackup = File('${databaseFile.path}.plaintext-migration');
    final walFile = File('${databaseFile.path}-wal');
    final shmFile = File('${databaseFile.path}-shm');
    if (await temporary.exists()) await temporary.delete();

    final source = sqlite3.open(databaseFile.path);
    try {
      source.execute('PRAGMA wal_checkpoint(FULL)');
      final escapedPath = _escape(temporary.path);
      source.execute("VACUUM INTO '$escapedPath'");
    } finally {
      source.close();
    }

    final encryptedCopy = sqlite3.open(temporary.path);
    try {
      encryptedCopy.execute("PRAGMA cipher = 'sqlcipher'");
      encryptedCopy.execute('PRAGMA legacy = 4');
      encryptedCopy.execute('PRAGMA rekey = "x\'$key\'"');
      encryptedCopy.select('SELECT count(*) FROM sqlite_master');
      final integrity = encryptedCopy.select('PRAGMA integrity_check');
      if (integrity.isEmpty ||
          integrity.first.values.first.toString().toLowerCase() != 'ok') {
        throw StateError('The encrypted database copy failed integrity check.');
      }
    } finally {
      encryptedCopy.close();
    }

    if (!_canOpenEncryptedDatabase(temporary.path, key)) {
      await temporary.delete();
      throw StateError('The encrypted database could not be reopened.');
    }

    if (await migrationBackup.exists()) await migrationBackup.delete();
    var originalMoved = false;
    try {
      await databaseFile.rename(migrationBackup.path);
      originalMoved = true;
      await temporary.rename(databaseFile.path);
      if (!_canOpenEncryptedDatabase(databaseFile.path, key)) {
        throw StateError(
          'The installed encrypted database failed verification.',
        );
      }
      if (await walFile.exists()) await walFile.delete();
      if (await shmFile.exists()) await shmFile.delete();
      if (await migrationBackup.exists()) await migrationBackup.delete();
    } catch (_) {
      if (await databaseFile.exists() && originalMoved) {
        await databaseFile.delete();
      }
      if (originalMoved && await migrationBackup.exists()) {
        await migrationBackup.rename(databaseFile.path);
      }
      if (await temporary.exists()) await temporary.delete();
      rethrow;
    }
  }
}
