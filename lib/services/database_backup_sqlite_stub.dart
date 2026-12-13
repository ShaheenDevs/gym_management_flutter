void rekeyDatabaseFile(
  String path, {
  required String? fromKey,
  required String? toKey,
}) {
  throw UnsupportedError(
    'Native SQLite file encryption is unavailable on this platform.',
  );
}
