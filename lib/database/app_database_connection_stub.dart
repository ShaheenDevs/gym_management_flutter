import 'package:drift/drift.dart';

LazyDatabase openDatabaseConnection({String? encryptionKey}) {
  throw UnsupportedError(
    'No database connection is available for this platform.',
  );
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
