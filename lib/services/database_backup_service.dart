import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:gym_management_flutter/database/app_database.dart';
import 'package:gym_management_flutter/database/app_database_connection.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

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
      throw ArgumentError.value(maxBackupsToKeep, 'maxBackupsToKeep', 'Must be at least 1.');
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
            jsonDecode(await manifestFile.readAsString()) as Map<String, dynamic>;
        results.add(
          DatabaseBackupResult(
            file: entity,
            manifestFile: manifestFile,
            createdAt: DateTime.parse(manifest['createdAt'] as String).toLocal(),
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
      final header = await backup.file.openRead(0, 16).first;
      if (!_bytesEqual(header, utf8.encode('SQLite format 3\u0000'))) {
        return false;
      }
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
      throw const FormatException('The backup manifest is invalid or incomplete.');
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

    if (!validateDatabaseBackup(backupFile.path, _database.schemaVersion)) {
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
    final copiedChecksum = await sha256.bind(temporaryFile.openRead()).first;
    if (copiedChecksum.toString() != backup.sha256) {
      await temporaryFile.delete();
      throw StateError('The staged backup copy failed checksum verification.');
    }
    if (await pendingFile.exists()) await pendingFile.delete();
    await temporaryFile.rename(pendingFile.path);
    await manifestFile.copy(pendingManifest.path);
    await marker.writeAsString(
      jsonEncode({
        'schemaVersion': backup.schemaVersion,
        'sha256': backup.sha256,
        'fileSizeBytes': backup.fileSizeBytes,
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

      final header = await backupFile.openRead(0, 16).first;
      final expectedHeader = utf8.encode('SQLite format 3\u0000');
      if (!_bytesEqual(header, expectedHeader)) {
        throw StateError('The generated file is not a valid SQLite database.');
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

  bool _bytesEqual(List<int> left, List<int> right) {
    if (left.length != right.length) return false;
    for (var index = 0; index < left.length; index++) {
      if (left[index] != right[index]) return false;
    }
    return true;
  }
}
