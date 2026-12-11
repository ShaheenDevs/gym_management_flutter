import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart';
import 'package:gym_management_flutter/database/app_database.dart';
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
  }) : _directoryProvider =
           directoryProvider ?? getApplicationDocumentsDirectory,
       _clock = clock ?? DateTime.now;

  final AppDatabase _database;
  final BackupDirectoryProvider _directoryProvider;
  final DateTime Function() _clock;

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
