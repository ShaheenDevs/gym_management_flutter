import 'package:drift/drift.dart';

import '../database/app_database.dart';

class GymSettingsRepository {
  GymSettingsRepository(this._database);

  final AppDatabase _database;

  Future<GymSetting?> getSettings() async {
    return (_database.select(
      _database.gymSettings,
    )..limit(1)).getSingleOrNull();
  }

  Future<void> saveThemeMode(String themeMode) async {
    const supportedModes = {'system', 'light', 'dark'};
    if (!supportedModes.contains(themeMode)) {
      throw ArgumentError.value(themeMode, 'themeMode');
    }

    final existing = await getSettings();
    if (existing == null) {
      await _database
          .into(_database.gymSettings)
          .insert(GymSettingsCompanion.insert(themeMode: Value(themeMode)));
      return;
    }

    await (_database.update(
      _database.gymSettings,
    )..where((table) => table.id.equals(existing.id))).write(
      GymSettingsCompanion(
        themeMode: Value(themeMode),
        updatedAt: Value(DateTime.now()),
      ),
    );
  }

  Future<void> saveSettings({
    required String gymName,
    required String phone,
    required String email,
    required String address,
    required String currencyCode,
    int sessionTimeoutMinutes = 5,
    int securityLogRetentionDays = 365,
  }) async {
    final existing = await getSettings();
    final values = GymSettingsCompanion(
      gymName: Value(gymName.trim()),
      phone: Value(phone.trim().isEmpty ? null : phone.trim()),
      email: Value(email.trim().isEmpty ? null : email.trim()),
      address: Value(address.trim().isEmpty ? null : address.trim()),
      currencyCode: Value(currencyCode.trim().toUpperCase()),
      sessionTimeoutMinutes: Value(sessionTimeoutMinutes.clamp(1, 60)),
      securityLogRetentionDays: Value(securityLogRetentionDays.clamp(30, 730)),
      updatedAt: Value(DateTime.now()),
    );

    if (existing == null) {
      await _database.into(_database.gymSettings).insert(values);
    } else {
      await (_database.update(
        _database.gymSettings,
      )..where((table) => table.id.equals(existing.id))).write(values);
    }
  }
}
