import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_management_flutter/database/app_database.dart';
import 'package:gym_management_flutter/repositories/dashboard_shortcut_repository.dart';

void main() {
  late AppDatabase database;
  late DashboardShortcutRepository repository;

  setUp(() {
    database = AppDatabase.forTesting(NativeDatabase.memory());
    repository = DashboardShortcutRepository(database);
  });

  tearDown(() async {
    await database.close();
  });

  test('provides popular dashboard shortcuts by default', () async {
    expect(
      await repository.getShortcutIds(),
      DashboardShortcutRepository.defaultShortcutIds,
    );
  });

  test('persists tab icon visibility independently of shortcuts', () async {
    expect(await repository.getTabIconsVisible(), isTrue);

    await repository.saveTabIconsVisible(false);
    expect(await repository.getTabIconsVisible(), isFalse);
    expect(
      await repository.getShortcutIds(),
      DashboardShortcutRepository.defaultShortcutIds,
    );

    await repository.saveShortcutIds(['attendance', 'members']);
    expect(await repository.getTabIconsVisible(), isFalse);

    await repository.saveTabIconsVisible(true);
    expect(await repository.getTabIconsVisible(), isTrue);
    expect(await repository.getShortcutIds(), ['attendance', 'members']);
  });

  test('recovers from malformed saved shortcut preferences', () async {
    await database
        .into(database.dashboardShortcutPreferences)
        .insert(
          DashboardShortcutPreferencesCompanion.insert(
            id: const Value(1),
            shortcutIds: const Value('members,unknown'),
          ),
        );

    expect(
      await repository.getShortcutIds(),
      DashboardShortcutRepository.defaultShortcutIds,
    );
  });

  test('saves device shortcuts and rejects unsupported selections', () async {
    await repository.saveShortcutIds(['attendance', 'members']);

    expect(await repository.getShortcutIds(), ['attendance', 'members']);
    await repository.saveShortcutIds(['plans']);
    expect(await repository.getShortcutIds(), ['plans']);
    expect(
      await database.select(database.dashboardShortcutPreferences).get(),
      hasLength(1),
    );

    await expectLater(
      repository.saveShortcutIds(['not-a-shortcut']),
      throwsA(isA<ArgumentError>()),
    );
    await expectLater(
      repository.saveShortcutIds(['members', 'members']),
      throwsA(isA<ArgumentError>()),
    );
    await expectLater(
      repository.saveShortcutIds([
        'members',
        'attendance',
        'payments',
        'plans',
        'users',
      ]),
      throwsA(isA<ArgumentError>()),
    );
  });
}
