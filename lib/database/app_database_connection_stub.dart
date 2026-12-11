import 'package:drift/drift.dart';

LazyDatabase openDatabaseConnection() {
  throw UnsupportedError(
    'No database connection is available for this platform.',
  );
}
