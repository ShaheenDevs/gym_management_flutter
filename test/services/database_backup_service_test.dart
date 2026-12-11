import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_management_flutter/database/app_database.dart';
import 'package:gym_management_flutter/services/database_backup_service.dart';

void main() {
  late AppDatabase database;
  late Directory temporaryDirectory;

  setUp(() async {
    database = AppDatabase.forTesting(NativeDatabase.memory());
    temporaryDirectory = await Directory.systemTemp.createTemp(
      'gym_backup_test_',
    );
  });

  tearDown(() async {
    await database.close();
    if (await temporaryDirectory.exists()) {
      await temporaryDirectory.delete(recursive: true);
    }
  });

  test('creates a valid SQLite snapshot and a checksum manifest', () async {
    await database.into(database.gymSettings).insert(
      GymSettingsCompanion.insert(gymName: const Value('Backup Test Gym')),
    );

    final service = DatabaseBackupService(
      database,
      directoryProvider: () async => temporaryDirectory,
      clock: () => DateTime.utc(2026, 12, 12, 10, 30),
    );

    final result = await service.createBackup();

    expect(await result.file.exists(), isTrue);
    expect(await result.manifestFile.exists(), isTrue);
    expect(result.fileSizeBytes, greaterThan(16));
    expect(result.schemaVersion, 13);
    expect(result.sha256, hasLength(64));

    final header = await result.file.openRead(0, 16).first;
    expect(
      utf8.decode(header),
      'SQLite format 3\u0000',
    );

    final manifest = jsonDecode(
      await result.manifestFile.readAsString(),
    ) as Map<String, dynamic>;
    expect(manifest['schemaVersion'], 13);
    expect(manifest['sha256'], result.sha256);
    expect(manifest['fileSizeBytes'], result.fileSizeBytes);

    final backupDatabase = AppDatabase.forTesting(
      NativeDatabase(File(result.file.path)),
    );
    try {
      final savedSettings = await backupDatabase
          .select(backupDatabase.gymSettings)
          .getSingle();
      expect(savedSettings.gymName, 'Backup Test Gym');
    } finally {
      await backupDatabase.close();
    }
  });

  test('creates a separate backup on each invocation', () async {
    var tick = 0;
    final service = DatabaseBackupService(
      database,
      directoryProvider: () async => temporaryDirectory,
      clock: () => DateTime.utc(2026, 12, 12, 10, 30).add(
        Duration(seconds: tick++),
      ),
    );

    final first = await service.createBackup();
    final second = await service.createBackup();

    expect(first.file.path, isNot(second.file.path));
    expect(await first.file.exists(), isTrue);
    expect(await second.file.exists(), isTrue);
  });
  test('lists backups and detects a modified backup checksum', () async {
    final service = DatabaseBackupService(
      database,
      directoryProvider: () async => temporaryDirectory,
      clock: () => DateTime.utc(2026, 12, 12, 11, 0),
    );
    final backup = await service.createBackup();

    expect(await service.verifyBackup(backup), isTrue);
    final history = await service.listBackups();
    expect(history, hasLength(1));
    expect(history.single.file.path, backup.file.path);

    await backup.file.writeAsBytes([1, 2, 3], mode: FileMode.append);
    expect(await service.verifyBackup(backup), isFalse);
  });
  test('stages only a verified backup and creates a safety backup', () async {
    await database.into(database.gymSettings).insert(
      GymSettingsCompanion.insert(gymName: const Value('Current Gym')),
    );
    var tick = 0;
    final service = DatabaseBackupService(
      database,
      directoryProvider: () async => temporaryDirectory,
      clock: () => DateTime.utc(2026, 12, 12, 12, 0).add(
        Duration(seconds: tick++),
      ),
    );
    final backup = await service.createBackup();

    await service.stageRestore(
      backupFile: backup.file,
      manifestFile: backup.manifestFile,
    );

    final pendingFile = File(
      '${temporaryDirectory.path}/pending_restore.sqlite',
    );
    expect(await pendingFile.exists(), isTrue);
    expect(await File('${pendingFile.path}.ready').exists(), isTrue);
    expect(await File('${pendingFile.path}.json').exists(), isTrue);
    expect(await service.listBackups(), hasLength(2));
    final currentSettings = await database.select(database.gymSettings).getSingle();
    expect(currentSettings.gymName, 'Current Gym');
  });

  test('rejects a backup with a tampered manifest before staging', () async {
    final service = DatabaseBackupService(
      database,
      directoryProvider: () async => temporaryDirectory,
      clock: () => DateTime.utc(2026, 12, 12, 13, 0),
    );
    final backup = await service.createBackup();
    await backup.manifestFile.writeAsString('{"format":"invalid"}');

    await expectLater(
      service.stageRestore(
        backupFile: backup.file,
        manifestFile: backup.manifestFile,
      ),
      throwsA(isA<FormatException>()),
    );
    expect(
      await File('${temporaryDirectory.path}/pending_restore.sqlite').exists(),
      isFalse,
    );
  });
}
