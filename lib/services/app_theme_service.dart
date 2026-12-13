import 'package:flutter/material.dart';
import 'package:gym_management_flutter/database/app_database.dart';
import 'package:gym_management_flutter/repositories/gym_settings_repository.dart';
import 'package:stacked/stacked_annotations.dart';

class AppThemeService extends ChangeNotifier {
  AppThemeService(AppDatabase database)
    : _settingsRepository = GymSettingsRepository(database);

  static AppThemeService fromLocator() =>
      AppThemeService(StackedLocator.instance<AppDatabase>());

  final GymSettingsRepository _settingsRepository;

  ThemeMode _themeMode = ThemeMode.system;

  ThemeMode get themeMode => _themeMode;

  Future<void> initialise() async {
    final settings = await _settingsRepository.getSettings();
    _themeMode = _parseThemeMode(settings?.themeMode);
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    if (_themeMode == mode) return;
    final previousMode = _themeMode;
    _themeMode = mode;
    notifyListeners();
    try {
      await _settingsRepository.saveThemeMode(mode.name);
    } catch (_) {
      _themeMode = previousMode;
      notifyListeners();
      rethrow;
    }
  }

  ThemeMode _parseThemeMode(String? value) => switch (value) {
    'light' => ThemeMode.light,
    'dark' => ThemeMode.dark,
    _ => ThemeMode.system,
  };
}
