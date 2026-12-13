import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqlite3/sqlite3.dart';

LazyDatabase openDatabaseConnection({String? encryptionKey}) {
  return LazyDatabase(() async {
    final directory = await getApplicationDocumentsDirectory();
    final file = File(p.join(directory.path, 'gym_management.sqlite'));

    return NativeDatabase.createInBackground(
      file,
      setup: encryptionKey == null
          ? null
          : (rawDb) {
              if (rawDb.select('PRAGMA cipher').isEmpty) {
                throw UnsupportedError(
                  'Encrypted SQLite support is unavailable in this build.',
                );
              }
              rawDb.execute("PRAGMA cipher = 'sqlcipher'");
              rawDb.execute('PRAGMA legacy = 4');
              rawDb.execute("PRAGMA key = \"x'$encryptionKey'\"");
              // Force page decryption now so a missing/wrong key fails before
              // Drift starts migrations or issues application queries.
              rawDb.select('SELECT count(*) FROM sqlite_master');
            },
    );
  });
}

bool validateDatabaseBackup(
  String path,
  int expectedSchemaVersion, {
  String? encryptionKey,
}) {
  try {
    final database = sqlite3.open(path, mode: OpenMode.readOnly);
    try {
      if (encryptionKey != null) {
        database.execute("PRAGMA cipher = 'sqlcipher'");
        database.execute('PRAGMA legacy = 4');
        database.execute("PRAGMA key = \"x'$encryptionKey'\"");
        database.select('SELECT count(*) FROM sqlite_master');
      }
      final integrity = database.select('PRAGMA integrity_check');
      final version = database.select('PRAGMA user_version');
      return integrity.isNotEmpty &&
          integrity.first.values.first.toString().toLowerCase() == 'ok' &&
          version.isNotEmpty &&
          version.first.values.first == expectedSchemaVersion;
    } finally {
      database.close();
    }
  } catch (_) {
    // Invalid, truncated, or unreadable SQLite files are not valid backups.
    return false;
  }
}

Future<bool> applyPendingDatabaseRestore({
  required int currentSchemaVersion,
  String? encryptionKey,
}) async {
  final directory = await getApplicationDocumentsDirectory();
  return applyPendingDatabaseRestoreInDirectory(
    directory: directory,
    currentSchemaVersion: currentSchemaVersion,
    encryptionKey: encryptionKey,
  );
}

/// Applies a staged restore and recovers safely if the app was terminated
/// after the replacement database was installed but before its marker cleared.
Future<bool> applyPendingDatabaseRestoreInDirectory({
  required Directory directory,
  required int currentSchemaVersion,
  String? encryptionKey,
}) async {
  final databaseFile = File(p.join(directory.path, 'gym_management.sqlite'));
  final pendingFile = File(p.join(directory.path, 'pending_restore.sqlite'));
  final pendingManifest = File('${pendingFile.path}.json');
  final marker = File('${pendingFile.path}.ready');

  if (!await marker.exists()) return false;

  final metadata =
      jsonDecode(await marker.readAsString()) as Map<String, dynamic>;
  final schemaVersion = metadata['schemaVersion'] as int?;
  final expectedSize = metadata['fileSizeBytes'] as int?;
  final expectedHash = metadata['sha256'] as String?;
  if (schemaVersion != currentSchemaVersion ||
      expectedSize == null ||
      expectedHash == null) {
    throw StateError(
      'The staged restore is incompatible or incomplete. The current database was not changed.',
    );
  }

  // A process can stop immediately after pending_restore.sqlite is renamed
  // into place. In that case the replacement is already active; verify it
  // against the still-present marker, then finish the interrupted cleanup.
  if (!await pendingFile.exists()) {
    if (!await databaseFile.exists() ||
        await databaseFile.length() != expectedSize) {
      throw StateError(
        'A staged restore is incomplete. The current database was not changed.',
      );
    }
    final installedHash = await sha256.bind(databaseFile.openRead()).first;
    if (installedHash.toString() != expectedHash ||
        !validateDatabaseBackup(
          databaseFile.path,
          currentSchemaVersion,
          encryptionKey: encryptionKey,
        )) {
      throw StateError(
        'The installed restore could not be verified. The recovery marker was preserved.',
      );
    }
    // The process may also stop between deleting the manifest and marker.
    // The marker contains the expected size/hash/schema needed to verify the
    // installed database, so a missing manifest is safe to finalize here.
    if (await pendingManifest.exists()) {
      final installedManifest =
          jsonDecode(await pendingManifest.readAsString())
              as Map<String, dynamic>;
      if (installedManifest['format'] != 'gym-management-sqlite-backup' ||
          installedManifest['schemaVersion'] != currentSchemaVersion ||
          installedManifest['sha256'] != expectedHash ||
          installedManifest['fileSizeBytes'] != expectedSize) {
        throw StateError(
          'The installed restore manifest is invalid. The recovery marker was preserved.',
        );
      }
      await pendingManifest.delete();
    }
    await marker.delete();
    return true;
  }

  if (!await pendingManifest.exists()) {
    throw StateError(
      'A staged restore is incomplete. The current database was not changed.',
    );
  }

  if (expectedSize != await pendingFile.length()) {
    throw StateError(
      'The staged restore is incompatible or incomplete. The current database was not changed.',
    );
  }

  if (encryptionKey == null) {
    final header = await pendingFile.openRead(0, 16).first;
    if (!_restoreBytesEqual(header, utf8.encode('SQLite format 3\u0000'))) {
      throw StateError(
        'The staged restore is not a valid SQLite file. The current database was not changed.',
      );
    }
  }
  final checksum = await sha256.bind(pendingFile.openRead()).first;
  if (checksum.toString() != expectedHash) {
    throw StateError(
      'The staged restore checksum is invalid. The current database was not changed.',
    );
  }

  final manifest =
      jsonDecode(await pendingManifest.readAsString()) as Map<String, dynamic>;
  if (manifest['format'] != 'gym-management-sqlite-backup' ||
      manifest['schemaVersion'] != currentSchemaVersion ||
      manifest['sha256'] != expectedHash ||
      manifest['fileSizeBytes'] != expectedSize) {
    throw StateError(
      'The staged restore manifest is invalid. The current database was not changed.',
    );
  }

  if (!validateDatabaseBackup(
    pendingFile.path,
    currentSchemaVersion,
    encryptionKey: encryptionKey,
  )) {
    throw StateError(
      'The staged restore failed SQLite integrity validation. The current database was not changed.',
    );
  }

  final suffix = DateTime.now().millisecondsSinceEpoch.toString();
  final previousDatabase = File(
    p.join(directory.path, 'gym_management_before_restore_$suffix.sqlite'),
  );
  final previousWal = File('${previousDatabase.path}-wal');
  final previousShm = File('${previousDatabase.path}-shm');
  final walFile = File('${databaseFile.path}-wal');
  final shmFile = File('${databaseFile.path}-shm');
  var databaseMoved = false;
  var walMoved = false;
  var shmMoved = false;

  try {
    if (await databaseFile.exists()) {
      await databaseFile.rename(previousDatabase.path);
      databaseMoved = true;
    }
    if (await walFile.exists()) {
      await walFile.rename(previousWal.path);
      walMoved = true;
    }
    if (await shmFile.exists()) {
      await shmFile.rename(previousShm.path);
      shmMoved = true;
    }
    await pendingFile.rename(databaseFile.path);
  } catch (_) {
    if (await databaseFile.exists() && databaseMoved) {
      await databaseFile.delete();
    }
    if (databaseMoved && await previousDatabase.exists()) {
      await previousDatabase.rename(databaseFile.path);
    }
    if (walMoved && await previousWal.exists()) {
      await previousWal.rename(walFile.path);
    }
    if (shmMoved && await previousShm.exists()) {
      await previousShm.rename(shmFile.path);
    }
    rethrow;
  }

  if (await pendingManifest.exists()) await pendingManifest.delete();
  if (await marker.exists()) await marker.delete();
  return true;
}

bool _restoreBytesEqual(List<int> left, List<int> right) {
  if (left.length != right.length) return false;
  for (var index = 0; index < left.length; index++) {
    if (left[index] != right[index]) return false;
  }
  return true;
}
