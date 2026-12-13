import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_management_flutter/database/app_database_connection_native.dart';
import 'package:sqlite3/sqlite3.dart';

void main() {
  late Directory directory;

  setUp(() async {
    directory = await Directory.systemTemp.createTemp('gym_restore_recovery_');
  });

  tearDown(() async {
    if (await directory.exists()) {
      await directory.delete(recursive: true);
    }
  });

  Future<File> createDatabase(String name) async {
    final file = File('${directory.path}/$name');
    final database = sqlite3.open(file.path);
    try {
      database.execute('PRAGMA user_version = 13');
      database.execute('CREATE TABLE restore_probe (value TEXT)');
      database.execute(
        "INSERT INTO restore_probe VALUES ('restored database')",
      );
    } finally {
      // ignore: deprecated_member_use
      database.dispose();
    }
    return file;
  }

  Future<void> writeRestoreMetadata(File databaseFile) async {
    final digest = await sha256.bind(databaseFile.openRead()).first;
    final manifest = <String, Object>{
      'format': 'gym-management-sqlite-backup',
      'schemaVersion': 13,
      'createdAt': DateTime.utc(2026, 12, 12).toIso8601String(),
      'fileName': 'pending_restore.sqlite',
      'fileSizeBytes': await databaseFile.length(),
      'sha256': digest.toString(),
    };
    await File(
      '${directory.path}/pending_restore.sqlite.json',
    ).writeAsString(jsonEncode(manifest));
    await File('${directory.path}/pending_restore.sqlite.ready').writeAsString(
      jsonEncode({
        'schemaVersion': 13,
        'fileSizeBytes': await databaseFile.length(),
        'sha256': digest.toString(),
      }),
    );
  }

  test('returns false for an unreadable SQLite backup', () async {
    final invalid = File('${directory.path}/invalid.sqlite');
    await invalid.writeAsString('not a sqlite database');

    expect(validateDatabaseBackup(invalid.path, 13), isFalse);
  });

  test(
    'finishes cleanup after a crash just after database replacement',
    () async {
      final installed = await createDatabase('gym_management.sqlite');
      await writeRestoreMetadata(installed);

      final applied = await applyPendingDatabaseRestoreInDirectory(
        directory: directory,
        currentSchemaVersion: 13,
      );

      expect(applied, isTrue);
      expect(await installed.exists(), isTrue);
      expect(
        await File('${directory.path}/pending_restore.sqlite.ready').exists(),
        isFalse,
      );
      expect(
        await File('${directory.path}/pending_restore.sqlite.json').exists(),
        isFalse,
      );
      expect(validateDatabaseBackup(installed.path, 13), isTrue);
    },
  );

  test('finishes cleanup if manifest was deleted before a crash', () async {
    final installed = await createDatabase('gym_management.sqlite');
    final digest = await sha256.bind(installed.openRead()).first;
    await File('${directory.path}/pending_restore.sqlite.ready').writeAsString(
      jsonEncode({
        'schemaVersion': 13,
        'fileSizeBytes': await installed.length(),
        'sha256': digest.toString(),
      }),
    );

    final applied = await applyPendingDatabaseRestoreInDirectory(
      directory: directory,
      currentSchemaVersion: 13,
    );

    expect(applied, isTrue);
    expect(await installed.exists(), isTrue);
    expect(
      await File('${directory.path}/pending_restore.sqlite.ready').exists(),
      isFalse,
    );
    expect(validateDatabaseBackup(installed.path, 13), isTrue);
  });

  test(
    'preserves recovery marker when installed database fails verification',
    () async {
      final installed = File('${directory.path}/gym_management.sqlite');
      await installed.writeAsString('not a sqlite database');
      final digest = await sha256.bind(installed.openRead()).first;
      await File(
        '${directory.path}/pending_restore.sqlite.ready',
      ).writeAsString(
        jsonEncode({
          'schemaVersion': 13,
          'fileSizeBytes': await installed.length(),
          'sha256': digest.toString(),
        }),
      );

      await expectLater(
        applyPendingDatabaseRestoreInDirectory(
          directory: directory,
          currentSchemaVersion: 13,
        ),
        throwsA(isA<StateError>()),
      );

      expect(
        await File('${directory.path}/pending_restore.sqlite.ready').exists(),
        isTrue,
      );
      expect(await installed.readAsString(), 'not a sqlite database');
    },
  );

  test(
    'installs a verified pending database and retains the previous copy',
    () async {
      await createDatabase('gym_management.sqlite');
      final pending = await createDatabase('pending_restore.sqlite');
      await writeRestoreMetadata(pending);

      final applied = await applyPendingDatabaseRestoreInDirectory(
        directory: directory,
        currentSchemaVersion: 13,
      );

      expect(applied, isTrue);
      expect(
        await File('${directory.path}/gym_management.sqlite').exists(),
        isTrue,
      );
      expect(await pending.exists(), isFalse);
      expect(
        directory.listSync().whereType<File>().any(
          (file) => file.path.contains('gym_management_before_restore_'),
        ),
        isTrue,
      );
      final retainedPrevious = directory
          .listSync()
          .whereType<File>()
          .firstWhere(
            (file) => file.path.contains('gym_management_before_restore_'),
          );
      expect(validateDatabaseBackup(retainedPrevious.path, 13), isTrue);
      expect(
        await File('${directory.path}/pending_restore.sqlite.ready').exists(),
        isFalse,
      );
    },
  );
}
