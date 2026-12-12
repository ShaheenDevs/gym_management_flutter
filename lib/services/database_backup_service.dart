import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:crypto/crypto.dart' show sha256;
import 'package:cryptography/cryptography.dart' as crypt;
import 'package:flutter/foundation.dart';
import 'package:gym_management_flutter/database/app_database.dart';
import 'package:gym_management_flutter/database/app_database_connection.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqlite3/sqlite3.dart';

typedef BackupDirectoryProvider = Future<Directory> Function();

class DatabaseBackupResult {
  const DatabaseBackupResult({
    required this.file,
    required this.manifestFile,
    required this.createdAt,
    required this.fileSizeBytes,
    required this.sha256,
    required this.schemaVersion,
  });

  final File file;
  final File manifestFile;
  final DateTime createdAt;
  final int fileSizeBytes;
  final String sha256;
  final int schemaVersion;

  String get fileName => p.basename(file.path);
}

class DatabaseBackupService {
  DatabaseBackupService(
    this._database, {
    BackupDirectoryProvider? directoryProvider,
    DateTime Function()? clock,
    this.maxBackupsToKeep = 10,
  }) : _directoryProvider =
           directoryProvider ?? getApplicationDocumentsDirectory,
       _clock = clock ?? DateTime.now {
    if (maxBackupsToKeep < 1) {
      throw ArgumentError.value(
        maxBackupsToKeep,
        'maxBackupsToKeep',
        'Must be at least 1.',
      );
    }
  }

  final AppDatabase _database;
  final BackupDirectoryProvider _directoryProvider;
  final DateTime Function() _clock;
  final int maxBackupsToKeep;

  Future<List<DatabaseBackupResult>> listBackups() async {
    if (kIsWeb) return const [];
    final documentsDirectory = await _directoryProvider();
    final backupDirectory = Directory(
      p.join(documentsDirectory.path, 'backups'),
    );
    if (!await backupDirectory.exists()) return const [];

    final results = <DatabaseBackupResult>[];
    await for (final entity in backupDirectory.list()) {
      if (entity is! File || !entity.path.endsWith('.sqlite')) continue;
      final manifestFile = File('${entity.path}.json');
      if (!await manifestFile.exists()) continue;
      try {
        final manifest =
            jsonDecode(await manifestFile.readAsString())
                as Map<String, dynamic>;
        results.add(
          DatabaseBackupResult(
            file: entity,
            manifestFile: manifestFile,
            createdAt: DateTime.parse(
              manifest['createdAt'] as String,
            ).toLocal(),
            fileSizeBytes: manifest['fileSizeBytes'] as int,
            sha256: manifest['sha256'] as String,
            schemaVersion: manifest['schemaVersion'] as int,
          ),
        );
      } catch (_) {
        // Ignore incomplete manifests; they are not safe export candidates.
      }
    }
    results.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return results;
  }

  Future<bool> verifyBackup(DatabaseBackupResult backup) async {
    if (kIsWeb ||
        !await backup.file.exists() ||
        !await backup.manifestFile.exists()) {
      return false;
    }
    try {
      final manifest =
          jsonDecode(await backup.manifestFile.readAsString())
              as Map<String, dynamic>;
      if (manifest['format'] != 'gym-management-sqlite-backup' ||
          manifest['fileName'] != backup.fileName ||
          manifest['schemaVersion'] != backup.schemaVersion ||
          manifest['schemaVersion'] != _database.schemaVersion ||
          manifest['fileSizeBytes'] != await backup.file.length()) {
        return false;
      }
      final key = _database.encryptionKey;
      final isReadable = validateDatabaseBackup(
            backup.file.path,
            _database.schemaVersion,
            encryptionKey: key,
          ) ||
          (key != null &&
              validateDatabaseBackup(
                backup.file.path,
                _database.schemaVersion,
              ));
      if (!isReadable) return false;
      final checksum = await sha256.bind(backup.file.openRead()).first;
      return checksum.toString() == manifest['sha256'] &&
          checksum.toString() == backup.sha256;
    } catch (_) {
      return false;
    }
  }

  /// Removes only verified backups beyond the configured retention count.
  /// Incomplete, corrupt, or incompatible backups are deliberately preserved.
  Future<int> pruneBackups() async {
    if (kIsWeb) return 0;
    final backups = await listBackups();
    final verified = <DatabaseBackupResult>[];
    for (final backup in backups) {
      if (await verifyBackup(backup)) verified.add(backup);
    }
    var removed = 0;
    for (final backup in verified.skip(maxBackupsToKeep)) {
      try {
        await backup.file.delete();
        if (await backup.manifestFile.exists()) {
          await backup.manifestFile.delete();
        }
        removed++;
      } catch (_) {
        // A failed deletion must not prevent the remaining backups being used.
      }
    }
    return removed;
  }

  static const _encryptionIterations = 210000;
  static const _encryptedBackupFormat = 'gym-management-encrypted-backup-v1';
  static const _encryptedBackupAad = 'gym-management-encrypted-backup';

  Future<File> createEncryptedExport(
    DatabaseBackupResult backup, {
    required String password,
  }) async {
    if (password.length < 10) {
      throw ArgumentError('Use a backup password with at least 10 characters.');
    }
    if (!await verifyBackup(backup)) {
      throw StateError('The source backup failed verification.');
    }

    final sourceManifest =
        jsonDecode(await backup.manifestFile.readAsString())
            as Map<String, dynamic>;
    var manifest = Map<String, dynamic>.from(sourceManifest);
    File? portableCopy;
    late final List<int> exportBytes;
    try {
      final databaseKey = _database.encryptionKey;
      if (databaseKey != null &&
          validateDatabaseBackup(
            backup.file.path,
            _database.schemaVersion,
            encryptionKey: databaseKey,
          )) {
        // The device-bound database key must not be required on another
        // installation. Decrypt a temporary copy, then protect the portable
        // payload with the user-supplied AES-GCM backup password.
        portableCopy = File(
          p.join(
            Directory.systemTemp.path,
            'gym_backup_portable_${DateTime.now().microsecondsSinceEpoch}.tmp',
          ),
        );
        await backup.file.copy(portableCopy.path);
        _rekeyDatabaseFile(portableCopy, fromKey: databaseKey, toKey: null);
        final checksum = await sha256.bind(portableCopy.openRead()).first;
        manifest = {
          ...manifest,
          'fileSizeBytes': await portableCopy.length(),
          'sha256': checksum.toString(),
        };
        exportBytes = await portableCopy.readAsBytes();
      } else {
        exportBytes = await backup.file.readAsBytes();
      }

      final aad = utf8.encode(jsonEncode(manifest));
      final salt = List<int>.generate(
        16,
        (_) => math.Random.secure().nextInt(256),
      );
      final algorithm = crypt.AesGcm.with256bits();
      final nonce = algorithm.newNonce();
      final passwordKey = await crypt.Pbkdf2(
        macAlgorithm: crypt.Hmac.sha256(),
        iterations: _encryptionIterations,
        bits: 256,
      ).deriveKey(secretKey: crypt.SecretKey(utf8.encode(password)), nonce: salt);
      final encrypted = await algorithm.encrypt(
        exportBytes,
        secretKey: passwordKey,
        nonce: nonce,
        aad: utf8.encode('$_encryptedBackupAad:${base64Encode(aad)}'),
      );

      final documentsDirectory = await _directoryProvider();
      final exportDirectory = Directory(
        p.join(documentsDirectory.path, 'backups', 'encrypted'),
      );
      await exportDirectory.create(recursive: true);
      final stamp = _clock().toUtc().toIso8601String().replaceAll(
        RegExp(r'[:.]'),
        '-',
      );
      final exportFile = File(
        p.join(exportDirectory.path, 'gym_backup_$stamp.gymbackup'),
      );
      final envelope = <String, Object>{
        'format': _encryptedBackupFormat,
        'cipher': 'AES-256-GCM',
        'kdf': 'PBKDF2-HMAC-SHA256',
        'iterations': _encryptionIterations,
        'salt': base64Encode(salt),
        'nonce': base64Encode(nonce),
        'manifest': manifest,
        'cipherText': base64Encode(encrypted.cipherText),
        'mac': base64Encode(encrypted.mac.bytes),
      };
      await exportFile.writeAsString(
        const JsonEncoder.withIndent('  ').convert(envelope),
        flush: true,
      );
      return exportFile;
    } finally {
      if (portableCopy != null && await portableCopy.exists()) {
        await portableCopy.delete();
      }
    }
  }

  Future<void> stageEncryptedRestore({
    required File encryptedFile,
    required String password,
  }) async {
    final decoded = jsonDecode(await encryptedFile.readAsString());
    if (decoded is! Map<String, dynamic> ||
        decoded['format'] != _encryptedBackupFormat ||
        decoded['cipher'] != 'AES-256-GCM' ||
        decoded['kdf'] != 'PBKDF2-HMAC-SHA256' ||
        decoded['iterations'] != _encryptionIterations ||
        decoded['manifest'] is! Map<String, dynamic> ||
        decoded['salt'] is! String ||
        decoded['nonce'] is! String ||
        decoded['cipherText'] is! String ||
        decoded['mac'] is! String) {
      throw const FormatException(
        'The encrypted backup file is invalid or unsupported.',
      );
    }

    final manifest = decoded['manifest'] as Map<String, dynamic>;
    if (manifest['format'] != 'gym-management-sqlite-backup' ||
        manifest['schemaVersion'] != _database.schemaVersion ||
        manifest['fileSizeBytes'] is! int ||
        manifest['sha256'] is! String ||
        manifest['createdAt'] is! String) {
      throw const FormatException(
        'The encrypted backup metadata is invalid or incompatible.',
      );
    }

    final aad = utf8.encode(jsonEncode(manifest));
    final salt = base64Decode(decoded['salt'] as String);
    final nonce = base64Decode(decoded['nonce'] as String);
    final cipherText = base64Decode(decoded['cipherText'] as String);
    final mac = crypt.Mac(base64Decode(decoded['mac'] as String));
    final key = await crypt.Pbkdf2(
      macAlgorithm: crypt.Hmac.sha256(),
      iterations: _encryptionIterations,
      bits: 256,
    ).deriveKey(secretKey: crypt.SecretKey(utf8.encode(password)), nonce: salt);

    late final List<int> plaintext;
    try {
      plaintext = await crypt.AesGcm.with256bits().decrypt(
        crypt.SecretBox(cipherText, nonce: nonce, mac: mac),
        secretKey: key,
        aad: utf8.encode('$_encryptedBackupAad:${base64Encode(aad)}'),
      );
    } on crypt.SecretBoxAuthenticationError {
      throw StateError(
        'The backup password is incorrect or the file was modified.',
      );
    }

    final importStamp = _clock().toUtc().microsecondsSinceEpoch;
    final importedFile = File(
      p.join(Directory.systemTemp.path, 'gym_encrypted_import_$importStamp.sqlite'),
    );
    final importedManifest = File('${importedFile.path}.json');
    try {
      await importedFile.writeAsBytes(plaintext, flush: true);
      final checksum = await sha256.bind(importedFile.openRead()).first;
      if (await importedFile.length() != manifest['fileSizeBytes'] ||
          checksum.toString() != manifest['sha256']) {
        throw StateError('Decrypted backup integrity verification failed.');
      }
      final normalizedManifest = <String, Object>{
        'format': 'gym-management-sqlite-backup',
        'schemaVersion': manifest['schemaVersion'] as int,
        'createdAt': manifest['createdAt'] as String,
        'fileName': p.basename(importedFile.path),
        'fileSizeBytes': await importedFile.length(),
        'sha256': checksum.toString(),
      };
      await importedManifest.writeAsString(jsonEncode(normalizedManifest));
      await stageRestore(
        backupFile: importedFile,
        manifestFile: importedManifest,
      );
    } finally {
      if (await importedFile.exists()) await importedFile.delete();
      if (await importedManifest.exists()) await importedManifest.delete();
    }
  }

  Future<void> stageRestore({
    required File backupFile,
    required File manifestFile,
  }) async {
    final decodedManifest = jsonDecode(await manifestFile.readAsString());
    if (decodedManifest is! Map<String, dynamic> ||
        decodedManifest['format'] != 'gym-management-sqlite-backup' ||
        decodedManifest['fileName'] != p.basename(backupFile.path) ||
        decodedManifest['createdAt'] is! String ||
        decodedManifest['fileSizeBytes'] is! int ||
        decodedManifest['sha256'] is! String ||
        decodedManifest['schemaVersion'] is! int) {
      throw const FormatException(
        'The backup manifest is invalid or incomplete.',
      );
    }
    final manifest = decodedManifest;
    final backup = DatabaseBackupResult(
      file: backupFile,
      manifestFile: manifestFile,
      createdAt: DateTime.parse(manifest['createdAt'] as String).toLocal(),
      fileSizeBytes: manifest['fileSizeBytes'] as int,
      sha256: manifest['sha256'] as String,
      schemaVersion: manifest['schemaVersion'] as int,
    );
    if (!await verifyBackup(backup)) {
      throw StateError(
        'Backup verification failed or the backup schema is incompatible.',
      );
    }

    final key = _database.encryptionKey;
    final isEncryptedForThisInstall = validateDatabaseBackup(
      backupFile.path,
      _database.schemaVersion,
      encryptionKey: key,
    );
    final isLegacyPlaintext = key != null &&
        validateDatabaseBackup(backupFile.path, _database.schemaVersion);
    if (!isEncryptedForThisInstall && !isLegacyPlaintext) {
      throw StateError(
        'The selected database failed SQLite integrity or schema validation.',
      );
    }

    // Create a fresh safety snapshot before queuing any replacement.
    await createBackup();
    final documentsDirectory = await _directoryProvider();
    final pendingFile = File(
      p.join(documentsDirectory.path, 'pending_restore.sqlite'),
    );
    final pendingManifest = File('${pendingFile.path}.json');
    final marker = File('${pendingFile.path}.ready');
    final temporaryFile = File('${pendingFile.path}.tmp');
    if (await temporaryFile.exists()) await temporaryFile.delete();
    await backupFile.copy(temporaryFile.path);
    if (isLegacyPlaintext) {
      _rekeyDatabaseFile(temporaryFile, fromKey: null, toKey: key);
    }
    final copiedChecksum = await sha256.bind(temporaryFile.openRead()).first;
    final copiedSize = await temporaryFile.length();
    if (!validateDatabaseBackup(
          temporaryFile.path,
          _database.schemaVersion,
          encryptionKey: key,
        ) ||
        (key == null &&
            !_bytesEqual(
              await temporaryFile.openRead(0, 16).first,
              utf8.encode('SQLite format 3\u0000'),
            ))) {
      await temporaryFile.delete();
      throw StateError('The staged backup copy failed validation.');
    }
    if (await pendingFile.exists()) await pendingFile.delete();
    await temporaryFile.rename(pendingFile.path);
    await pendingManifest.writeAsString(
      jsonEncode({
        'format': 'gym-management-sqlite-backup',
        'schemaVersion': backup.schemaVersion,
        'createdAt': backup.createdAt.toUtc().toIso8601String(),
        'fileName': p.basename(pendingFile.path),
        'sha256': copiedChecksum.toString(),
        'fileSizeBytes': copiedSize,
      }),
      flush: true,
    );
    await marker.writeAsString(
      jsonEncode({
        'schemaVersion': backup.schemaVersion,
        'sha256': copiedChecksum.toString(),
        'fileSizeBytes': copiedSize,
      }),
      flush: true,
    );
  }

  Future<DatabaseBackupResult> createBackup() async {
    if (kIsWeb) {
      throw UnsupportedError(
        'Database file backups are not available on the web platform.',
      );
    }

    final integrity = await _database
        .customSelect('PRAGMA integrity_check')
        .getSingle();
    final integrityResult = integrity.read<String>('integrity_check');
    if (integrityResult.toLowerCase() != 'ok') {
      throw StateError('The database integrity check failed.');
    }

    final documentsDirectory = await _directoryProvider();
    final backupDirectory = Directory(
      p.join(documentsDirectory.path, 'backups'),
    );
    await backupDirectory.create(recursive: true);

    final createdAt = _clock();
    final stamp = createdAt.toUtc().toIso8601String().replaceAll(
      RegExp(r'[:.]'),
      '-',
    );
    final backupFile = File(
      p.join(backupDirectory.path, 'gym_backup_$stamp.sqlite'),
    );
    final manifestFile = File('${backupFile.path}.json');

    try {
      // VACUUM INTO creates a consistent SQLite snapshot, including committed
      // WAL content, without copying a live database/WAL file pair.
      await _database.customStatement('PRAGMA wal_checkpoint(FULL)');
      final escapedPath = backupFile.path.replaceAll("'", "''");
      await _database.customStatement("VACUUM INTO '$escapedPath'");

      if (!await backupFile.exists()) {
        throw StateError('The database backup file was not created.');
      }

      final fileSize = await backupFile.length();
      if (fileSize <= 16) {
        throw StateError('The database backup file is incomplete.');
      }

      final key = _database.encryptionKey;
      if (key != null &&
          !validateDatabaseBackup(
            backupFile.path,
            _database.schemaVersion,
            encryptionKey: key,
          )) {
        if (!validateDatabaseBackup(
          backupFile.path,
          _database.schemaVersion,
        )) {
          throw StateError('The generated file is not a valid SQLite database.');
        }
        _rekeyDatabaseFile(backupFile, fromKey: null, toKey: key);
      }
      if (!validateDatabaseBackup(
        backupFile.path,
        _database.schemaVersion,
        encryptionKey: key,
      )) {
        throw StateError('The generated database backup failed validation.');
      }

      final checksum = await sha256.bind(backupFile.openRead()).first;
      final manifest = <String, Object>{
        'format': 'gym-management-sqlite-backup',
        'schemaVersion': _database.schemaVersion,
        'createdAt': createdAt.toUtc().toIso8601String(),
        'fileName': p.basename(backupFile.path),
        'fileSizeBytes': fileSize,
        'sha256': checksum.toString(),
      };
      await manifestFile.writeAsString(
        const JsonEncoder.withIndent('  ').convert(manifest),
        flush: true,
      );

      // Retention is best-effort: a cleanup problem must never invalidate a
      // successfully created backup.
      try {
        await pruneBackups();
      } catch (_) {
        // Preserve the newly created backup even if cleanup is unavailable.
      }

      return DatabaseBackupResult(
        file: backupFile,
        manifestFile: manifestFile,
        createdAt: createdAt,
        fileSizeBytes: fileSize,
        sha256: checksum.toString(),
        schemaVersion: _database.schemaVersion,
      );
    } catch (_) {
      if (await backupFile.exists()) {
        await backupFile.delete();
      }
      if (await manifestFile.exists()) {
        await manifestFile.delete();
      }
      rethrow;
    }
  }

  void _rekeyDatabaseFile(
    File file, {
    required String? fromKey,
    required String? toKey,
  }) {
    final database = sqlite3.open(file.path);
    try {
      if (fromKey != null) {
        database.execute("PRAGMA cipher = 'sqlcipher'");
        database.execute('PRAGMA legacy = 4');
        database.execute("PRAGMA key = \"x'$fromKey'\"");
        database.select('SELECT count(*) FROM sqlite_master');
      }
      if (fromKey == null && toKey != null) {
        database.execute("PRAGMA cipher = 'sqlcipher'");
        database.execute('PRAGMA legacy = 4');
              rawDb.execute('PRAGMA legacy = 4');
      }
      if (toKey == null) {
        database.execute("PRAGMA rekey = ''");
      } else {
        database.execute("PRAGMA rekey = \"x'$toKey'\"");
      }
      database.select('SELECT count(*) FROM sqlite_master');
      final integrity = database.select('PRAGMA integrity_check');
      if (integrity.isEmpty ||
          integrity.first.values.first.toString().toLowerCase() != 'ok') {
        throw StateError('The database encryption transition failed integrity validation.');
      }
    } finally {
      database.close();
    }
  }

  bool _bytesEqual(List<int> left, List<int> right) {
    if (left.length != right.length) return false;
    for (var index = 0; index < left.length; index++) {
      if (left[index] != right[index]) return false;
    }
    return true;
  }
}
