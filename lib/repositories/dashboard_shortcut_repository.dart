import 'package:drift/drift.dart';

import '../database/app_database.dart';

class DashboardShortcutRepository {
  DashboardShortcutRepository(this._database);

  final AppDatabase _database;

  static const defaultShortcutIds = [
    'members',
    'attendance',
    'payments',
    'plans',
  ];
  static const supportedShortcutIds = {
    'members',
    'attendance',
    'payments',
    'plans',
    'users',
    'settings',
    'staff',
    'fitness',
    'business',
    'operations',
  };
  static const _tabIconPreferenceId = 2;

  Future<List<String>> getShortcutIds() async {
    final preferences = await (_database.select(
      _database.dashboardShortcutPreferences,
    )..where((row) => row.id.equals(1))).getSingleOrNull();
    if (preferences == null) return defaultShortcutIds;
    final shortcutIds = preferences.shortcutIds
        .split(',')
        .toList(growable: false);
    if (shortcutIds.isEmpty ||
        shortcutIds.length > 4 ||
        shortcutIds.toSet().length != shortcutIds.length ||
        shortcutIds.any((id) => !supportedShortcutIds.contains(id))) {
      // Recover safely from stale or malformed local preferences.
      return defaultShortcutIds;
    }
    return shortcutIds;
  }

  Future<bool> getTabIconsVisible() async {
    final preferences = await (_database.select(
      _database.dashboardShortcutPreferences,
    )..where((row) => row.id.equals(_tabIconPreferenceId))).getSingleOrNull();
    return preferences?.shortcutIds != 'false';
  }

  Future<void> saveTabIconsVisible(bool visible) async {
    await _database
        .into(_database.dashboardShortcutPreferences)
        .insertOnConflictUpdate(
          DashboardShortcutPreferencesCompanion.insert(
            id: const Value(_tabIconPreferenceId),
            shortcutIds: Value(visible.toString()),
            updatedAt: Value(DateTime.now()),
          ),
        );
  }

  Future<void> saveShortcutIds(List<String> shortcutIds) async {
    if (shortcutIds.toSet().length != shortcutIds.length) {
      throw ArgumentError('Dashboard shortcuts must not contain duplicates.');
    }
    final uniqueIds = shortcutIds.toList(growable: false);
    if (uniqueIds.isEmpty || uniqueIds.length > 4) {
      throw ArgumentError('Choose between one and four dashboard shortcuts.');
    }
    if (uniqueIds.any((id) => !supportedShortcutIds.contains(id))) {
      throw ArgumentError('One or more dashboard shortcuts are not supported.');
    }

    await _database
        .into(_database.dashboardShortcutPreferences)
        .insertOnConflictUpdate(
          DashboardShortcutPreferencesCompanion.insert(
            id: const Value(1),
            shortcutIds: Value(uniqueIds.join(',')),
            updatedAt: Value(DateTime.now()),
          ),
        );
  }
}
