import 'package:drift/drift.dart';
import 'package:drift/wasm.dart';

LazyDatabase openDatabaseConnection({String? encryptionKey}) {
  return LazyDatabase(() async {
    final result = await WasmDatabase.open(
      databaseName: 'gym_management',
      sqlite3Uri: Uri.parse('sqlite3.wasm'),
      driftWorkerUri: Uri.parse('drift_worker.js'),
    );

    return result.resolvedExecutor;
  });
}

Future<bool> applyPendingDatabaseRestore({
  required int currentSchemaVersion,
  String? encryptionKey,
}) async => false;

bool validateDatabaseBackup(
  String path,
  int expectedSchemaVersion, {
  String? encryptionKey,
}) => false;
