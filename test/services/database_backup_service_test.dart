import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_management_flutter/database/app_database.dart';
import 'package:gym_management_flutter/database/app_database_connection.dart';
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
    await database
        .into(database.gymSettings)
        .insert(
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
    expect(result.schemaVersion, AppDatabase.currentSchemaVersion);
    expect(result.sha256, hasLength(64));

    final header = await result.file.openRead(0, 16).first;
    expect(utf8.decode(header), 'SQLite format 3\u0000');

    final manifest =
        jsonDecode(await result.manifestFile.readAsString())
            as Map<String, dynamic>;
    expect(manifest['schemaVersion'], AppDatabase.currentSchemaVersion);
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

  test(
    'encrypted database backups remain encrypted and portable exports restore',
    () async {
      const encryptionKey =
          '0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef';
      final liveDatabaseFile = File(
        '${temporaryDirectory.path}/live_encrypted.sqlite',
      );
      final encryptedDatabase = AppDatabase.forTesting(
        NativeDatabase.createInBackground(
          liveDatabaseFile,
          setup: (rawDb) {
            rawDb.execute("PRAGMA cipher = 'sqlcipher'");
            rawDb.execute('PRAGMA legacy = 4');
            rawDb.execute("PRAGMA key = \"x'$encryptionKey'\"");
          },
        ),
        encryptionKey: encryptionKey,
      );
      try {
        await encryptedDatabase
            .into(encryptedDatabase.gymSettings)
            .insert(
              GymSettingsCompanion.insert(
                gymName: const Value('Encrypted Portable Gym'),
              ),
            );
        final service = DatabaseBackupService(
          encryptedDatabase,
          directoryProvider: () async => temporaryDirectory,
        );
        final backup = await service.createBackup();

        expect(
          validateDatabaseBackup(
            backup.file.path,
            encryptedDatabase.schemaVersion,
            encryptionKey: encryptionKey,
          ),
          isTrue,
        );
        expect(await service.verifyBackup(backup), isTrue);

        final portable = await service.createEncryptedExport(
          backup,
          password: 'PortableBackupPassword123!',
        );
        expect(
          await portable.readAsString(),
          isNot(contains('Encrypted Portable Gym')),
        );

        await service.stageEncryptedRestore(
          encryptedFile: portable,
          password: 'PortableBackupPassword123!',
        );
        final pending = File(
          '${temporaryDirectory.path}/pending_restore.sqlite',
        );
        expect(
          validateDatabaseBackup(
            pending.path,
            encryptedDatabase.schemaVersion,
            encryptionKey: encryptionKey,
          ),
          isTrue,
        );
      } finally {
        await encryptedDatabase.close();
      }
    },
  );

  test('creates a separate backup on each invocation', () async {
    var tick = 0;
    final service = DatabaseBackupService(
      database,
      directoryProvider: () async => temporaryDirectory,
      clock: () =>
          DateTime.utc(2026, 12, 12, 10, 30).add(Duration(seconds: tick++)),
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

  test('retains only the newest verified backups', () async {
    var tick = 0;
    final service = DatabaseBackupService(
      database,
      directoryProvider: () async => temporaryDirectory,
      maxBackupsToKeep: 2,
      clock: () =>
          DateTime.utc(2026, 12, 12, 14, 0).add(Duration(seconds: tick++)),
    );

    final first = await service.createBackup();
    final second = await service.createBackup();
    final third = await service.createBackup();

    expect(await first.file.exists(), isFalse);
    expect(await first.manifestFile.exists(), isFalse);
    expect(await second.file.exists(), isTrue);
    expect(await third.file.exists(), isTrue);
    final history = await service.listBackups();
    expect(history, hasLength(2));
    expect(history.first.file.path, third.file.path);
    expect(history.last.file.path, second.file.path);
  });

  test('does not prune a backup whose checksum is invalid', () async {
    var tick = 0;
    final service = DatabaseBackupService(
      database,
      directoryProvider: () async => temporaryDirectory,
      maxBackupsToKeep: 1,
      clock: () =>
          DateTime.utc(2026, 12, 12, 15, 0).add(Duration(seconds: tick++)),
    );

    final older = await service.createBackup();
    await older.file.writeAsBytes([9], mode: FileMode.append);
    final newer = await service.createBackup();

    expect(await older.file.exists(), isTrue);
    expect(await older.manifestFile.exists(), isTrue);
    expect(await newer.file.exists(), isTrue);
    expect(await service.pruneBackups(), 0);
  });

  test('stages only a verified backup and creates a safety backup', () async {
    await database
        .into(database.gymSettings)
        .insert(
          GymSettingsCompanion.insert(gymName: const Value('Current Gym')),
        );
    var tick = 0;
    final service = DatabaseBackupService(
      database,
      directoryProvider: () async => temporaryDirectory,
      clock: () =>
          DateTime.utc(2026, 12, 12, 12, 0).add(Duration(seconds: tick++)),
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
    final currentSettings = await database
        .select(database.gymSettings)
        .getSingle();
    expect(currentSettings.gymName, 'Current Gym');
  });

  test(
    'encrypted backup export restores only with the correct password',
    () async {
      await database
          .into(database.gymSettings)
          .insert(
            GymSettingsCompanion.insert(gymName: const Value('Encrypted Gym')),
          );
      var tick = 0;
      final service = DatabaseBackupService(
        database,
        directoryProvider: () async => temporaryDirectory,
        clock: () =>
            DateTime.utc(2026, 12, 12, 16, 0).add(Duration(seconds: tick++)),
      );
      final backup = await service.createBackup();
      final encrypted = await service.createEncryptedExport(
        backup,
        password: 'StrongBackupPass123!',
      );

      expect(encrypted.path, endsWith('.gymbackup'));
      final contents = await encrypted.readAsString();
      expect(contents, contains('AES-256-GCM'));
      expect(contents, isNot(contains('Encrypted Gym')));

      await service.stageEncryptedRestore(
        encryptedFile: encrypted,
        password: 'StrongBackupPass123!',
      );
      expect(
        await File(
          '${temporaryDirectory.path}/pending_restore.sqlite',
        ).exists(),
        isTrue,
      );
      expect(
        await File(
          '${temporaryDirectory.path}/pending_restore.sqlite.ready',
        ).exists(),
        isTrue,
      );
    },
  );

  test('encrypted backup rejects an incorrect password', () async {
    final service = DatabaseBackupService(
      database,
      directoryProvider: () async => temporaryDirectory,
      clock: () => DateTime.utc(2026, 12, 12, 17, 0),
    );
    final backup = await service.createBackup();
    final encrypted = await service.createEncryptedExport(
      backup,
      password: 'CorrectBackupPassword!',
    );

    await expectLater(
      service.stageEncryptedRestore(
        encryptedFile: encrypted,
        password: 'WrongBackupPassword!',
      ),
      throwsA(isA<StateError>()),
    );
    expect(
      await File('${temporaryDirectory.path}/pending_restore.sqlite').exists(),
      isFalse,
    );
  });

  test('encrypted backup rejects modified ciphertext and metadata', () async {
    final service = DatabaseBackupService(
      database,
      directoryProvider: () async => temporaryDirectory,
      clock: () => DateTime.utc(2026, 12, 12, 18, 0),
    );
    final backup = await service.createBackup();
    final encrypted = await service.createEncryptedExport(
      backup,
      password: 'CorrectBackupPassword!',
    );

    final original =
        jsonDecode(await encrypted.readAsString()) as Map<String, dynamic>;
    final changedCipher = Map<String, dynamic>.from(original);
    final cipherBytes = base64Decode(original['cipherText'] as String);
    cipherBytes[0] ^= 1;
    changedCipher['cipherText'] = base64Encode(cipherBytes);
    await encrypted.writeAsString(jsonEncode(changedCipher));

    await expectLater(
      service.stageEncryptedRestore(
        encryptedFile: encrypted,
        password: 'CorrectBackupPassword!',
      ),
      throwsA(isA<StateError>()),
    );
    expect(
      await File('${temporaryDirectory.path}/pending_restore.sqlite').exists(),
      isFalse,
    );

    final changedMetadata = Map<String, dynamic>.from(original);
    changedMetadata['manifest'] = Map<String, dynamic>.from(
      original['manifest'] as Map<String, dynamic>,
    )..['createdAt'] = DateTime.utc(2026, 12, 13).toIso8601String();
    await encrypted.writeAsString(jsonEncode(changedMetadata));

    await expectLater(
      service.stageEncryptedRestore(
        encryptedFile: encrypted,
        password: 'CorrectBackupPassword!',
      ),
      throwsA(isA<StateError>()),
    );
    expect(
      await File('${temporaryDirectory.path}/pending_restore.sqlite').exists(),
      isFalse,
    );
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
