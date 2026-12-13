import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_management_flutter/database/app_database.dart';
import 'package:gym_management_flutter/repositories/gym_settings_repository.dart';

void main() {
  late AppDatabase database;
  late GymSettingsRepository repository;

  setUp(() {
    database = AppDatabase.forTesting(NativeDatabase.memory());
    repository = GymSettingsRepository(database);
  });

  tearDown(() async {
    await database.close();
  });

  test('creates gym settings and normalizes currency code', () async {
    await repository.saveSettings(
      gymName: '  Fit Zone  ',
      phone: '03001234567',
      email: 'hello@example.com',
      address: 'Faisalabad',
      currencyCode: 'pkr',
    );

    final settings = await repository.getSettings();

    expect(settings?.gymName, 'Fit Zone');
    expect(settings?.phone, '03001234567');
    expect(settings?.currencyCode, 'PKR');
  });

  test('updates the existing settings row instead of duplicating it', () async {
    await repository.saveSettings(
      gymName: 'Fit Zone',
      phone: '',
      email: '',
      address: '',
      currencyCode: 'PKR',
    );
    await repository.saveSettings(
      gymName: 'Fit Zone Fitness',
      phone: '03111234567',
      email: '',
      address: '',
      currencyCode: 'USD',
    );

    final settings = await repository.getSettings();
    final rows = await database.select(database.gymSettings).get();

    expect(rows, hasLength(1));
    expect(settings?.gymName, 'Fit Zone Fitness');
    expect(settings?.phone, '03111234567');
    expect(settings?.currencyCode, 'USD');
  });

  test('saves app theme without replacing the gym profile', () async {
    await repository.saveSettings(
      gymName: 'Fit Zone',
      phone: '03001234567',
      email: '',
      address: '',
      currencyCode: 'PKR',
    );

    await repository.saveThemeMode('dark');

    final settings = await repository.getSettings();
    expect(settings?.themeMode, 'dark');
    expect(settings?.gymName, 'Fit Zone');
    await expectLater(repository.saveThemeMode('sepia'), throwsArgumentError);
  });

  test('persists and clamps security audit retention settings', () async {
    await repository.saveSettings(
      gymName: 'Fit Zone',
      phone: '',
      email: '',
      address: '',
      currencyCode: 'PKR',
      securityLogRetentionDays: 180,
    );
    expect((await repository.getSettings())?.securityLogRetentionDays, 180);

    await repository.saveSettings(
      gymName: 'Fit Zone',
      phone: '',
      email: '',
      address: '',
      currencyCode: 'PKR',
      securityLogRetentionDays: 5,
    );
    expect((await repository.getSettings())?.securityLogRetentionDays, 30);
  });

  test(
    'persists the configurable inactivity timeout and clamps invalid values',
    () async {
      await repository.saveSettings(
        gymName: 'Fit Zone',
        phone: '',
        email: '',
        address: '',
        currencyCode: 'PKR',
        sessionTimeoutMinutes: 15,
      );
      expect((await repository.getSettings())?.sessionTimeoutMinutes, 15);

      await repository.saveSettings(
        gymName: 'Fit Zone',
        phone: '',
        email: '',
        address: '',
        currencyCode: 'PKR',
        sessionTimeoutMinutes: 0,
      );
      expect((await repository.getSettings())?.sessionTimeoutMinutes, 1);
    },
  );
}
