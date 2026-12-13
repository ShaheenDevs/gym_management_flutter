import 'package:sqlite3/sqlite3.dart';

void rekeyDatabaseFile(
  String path, {
  required String? fromKey,
  required String? toKey,
}) {
  final database = sqlite3.open(path);
  try {
    if (fromKey != null) {
      database.execute("PRAGMA cipher = 'sqlcipher'");
      database.execute('PRAGMA legacy = 4');
      database.execute("PRAGMA key = \"x'$fromKey'\"");
      database.select('SELECT count(*) FROM sqlite_master');
    }
    if (fromKey == null && toKey != null) {
      database.execute("PRAGMA cipher = 'sqlcipher'");
      database.execute('PRAGMA legacy = 4');
    }
    if (toKey == null) {
      database.execute("PRAGMA rekey = ''");
    } else {
      database.execute("PRAGMA rekey = \"x'$toKey'\"");
    }
    database.select('SELECT count(*) FROM sqlite_master');
    final integrity = database.select('PRAGMA integrity_check');
    if (integrity.isEmpty ||
        integrity.first.values.first.toString().toLowerCase() != 'ok') {
      throw StateError(
        'The database encryption transition failed integrity validation.',
      );
    }
  } finally {
    database.close();
  }
}
