import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_management_flutter/services/database_encryption_service.dart';
import 'package:sqlite3/sqlite3.dart';

class MemoryDatabaseKeyStore implements DatabaseEncryptionKeyStore {
  String? value;

  @override
  Future<String?> readKey() async => value;

  @override
  Future<void> writeKey(String key) async {
    value = key;
  }

  @override
  Future<void> deleteKey() async {
    value = null;
  }
}

void main() {
  late Directory directory;
  late File databaseFile;
  late MemoryDatabaseKeyStore keyStore;

  setUp(() async {
    directory = await Directory.systemTemp.createTemp('gym_db_encryption_');
    databaseFile = File('${directory.path}/gym_management.sqlite');
    keyStore = MemoryDatabaseKeyStore();
  });

  tearDown(() async {
    if (await directory.exists()) {
      await directory.delete(recursive: true);
    }
  });

  Future<void> createPlaintextDatabase() async {
    final database = sqlite3.open(databaseFile.path);
    try {
      database.execute('CREATE TABLE sample_data (value TEXT NOT NULL)');
      database.execute(
        "INSERT INTO sample_data (value) VALUES ('Sensitive Gym Member')",
      );
      database.execute('PRAGMA user_version = 18');
    } finally {
      database.dispose();
    }
  }

  test('encrypts an existing plaintext database and preserves its data', () async {
    await createPlaintextDatabase();
    final service = DatabaseEncryptionService(
      keyStore: keyStore,
      directoryProvider: () async => directory,
    );

    final key = await service.initialize();

    expect(keyStore.value, key);
    expect(await databaseFile.exists(), isTrue);
    expect(await File('${databaseFile.path}.plaintext-migration').exists(), isFalse);
    final header = await databaseFile.openRead(0, 16).first;
    expect(
      base64Encode(header),
      isNot(base64Encode(utf8.encode('SQLite format 3\u0000'))),
    );

    final encrypted = sqlite3.open(databaseFile.path, mode: OpenMode.readOnly);
    try {
      encrypted.execute("PRAGMA cipher = 'aes256gcm'");
      encrypted.execute("PRAGMA cipher = 'aes256gcm'");
      encrypted.execute("PRAGMA key = \"x'$key'\"");
      final row = encrypted.select('SELECT value FROM sample_data').single;
      expect(row['value'], 'Sensitive Gym Member');
      expect(
        encrypted.select('PRAGMA integrity_check').single.values.first,
        'ok',
      );
    } finally {
      encrypted.dispose();
    }
  });

  test('resumes encryption when key was stored before a previous interruption', () async {
    await createPlaintextDatabase();
    keyStore.value = List<String>.filled(64, 'a').join();
    final service = DatabaseEncryptionService(
      keyStore: keyStore,
      directoryProvider: () async => directory,
    );

    final key = await service.initialize();

    expect(key, keyStore.value);
    final encrypted = sqlite3.open(databaseFile.path, mode: OpenMode.readOnly);
    try {
      encrypted.execute("PRAGMA key = \"x'$key'\"");
      expect(
        encrypted.select('SELECT value FROM sample_data').single['value'],
        'Sensitive Gym Member',
      );
    } finally {
      encrypted.dispose();
    }
  });

  test('does not replace an encrypted database when the stored key is wrong', () async {
    await createPlaintextDatabase();
    final service = DatabaseEncryptionService(
      keyStore: keyStore,
      directoryProvider: () async => directory,
    );
    final correctKey = await service.initialize();
    final before = await databaseFile.readAsBytes();
    keyStore.value = List<String>.filled(64, 'b').join();

    await expectLater(
      service.initialize(),
      throwsA(isA<StateError>()),
    );

    expect(await databaseFile.readAsBytes(), before);
    final stillReadable = sqlite3.open(databaseFile.path, mode: OpenMode.readOnly);
    try {
      stillReadable.execute("PRAGMA cipher = 'aes256gcm'");
      stillReadable.execute("PRAGMA key = \"x'$correctKey'\"");
      expect(
        stillReadable.select('SELECT value FROM sample_data').single['value'],
        'Sensitive Gym Member',
      );
    } finally {
      stillReadable.dispose();
    }
  });

  test('creates and stores a key on first launch without an existing database', () async {
    final service = DatabaseEncryptionService(
      keyStore: keyStore,
      directoryProvider: () async => directory,
    );

    final key = await service.initialize();

    expect(key, hasLength(64));
    expect(keyStore.value, key);
    expect(await databaseFile.exists(), isFalse);
  });
}
