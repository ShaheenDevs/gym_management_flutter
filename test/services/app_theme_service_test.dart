import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_management_flutter/database/app_database.dart';
import 'package:gym_management_flutter/services/app_theme_service.dart';

void main() {
  late AppDatabase database;

  setUp(() {
    database = AppDatabase.forTesting(NativeDatabase.memory());
  });

  tearDown(() async {
    await database.close();
  });

  test('loads and persists the selected theme mode', () async {
    final service = AppThemeService(database);
    await service.initialise();
    expect(service.themeMode, ThemeMode.system);

    await service.setThemeMode(ThemeMode.dark);

    final restartedService = AppThemeService(database);
    await restartedService.initialise();
    expect(restartedService.themeMode, ThemeMode.dark);
  });
}
