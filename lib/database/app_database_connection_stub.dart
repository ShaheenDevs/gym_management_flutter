import 'package:drift/drift.dart';

LazyDatabase openDatabaseConnection() {
  throw UnsupportedError(
    'No database connection is available for this platform.',
  );
}

Future<bool> applyPendingDatabaseRestore({
  required int currentSchemaVersion,
}) async => false;

bool validateDatabaseBackup(String path, int expectedSchemaVersion) => false;
