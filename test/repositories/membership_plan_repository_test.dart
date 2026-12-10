import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_management_flutter/database/app_database.dart';
import 'package:gym_management_flutter/repositories/membership_plan_repository.dart';

void main() {
  late AppDatabase database;
  late LocalMembershipPlanRepository repository;

  setUp(() {
    database = AppDatabase.forTesting(NativeDatabase.memory());
    repository = LocalMembershipPlanRepository(database);
  });

  tearDown(() async {
    await database.close();
  });

  MembershipPlansCompanion plan({
    String name = 'Monthly',
    int days = 30,
    int price = 500000,
  }) {
    return MembershipPlansCompanion.insert(
      name: name,
      durationDays: days,
      priceMinorUnits: price,
    );
  }

  test('creates and retrieves a membership plan', () async {
    final id = await repository.addPlan(plan());
    final saved = await repository.getPlanById(id);

    expect(saved?.name, 'Monthly');
    expect(saved?.durationDays, 30);
    expect(saved?.priceMinorUnits, 500000);
    expect(saved?.currencyCode, 'PKR');
    expect(saved?.isActive, isTrue);
  });

  test('returns active plans separately from inactive plans', () async {
    final activeId = await repository.addPlan(plan());
    final inactiveId = await repository.addPlan(plan(name: 'Annual'));

    await repository.setPlanActive(inactiveId, false);

    expect((await repository.getActivePlans()).map((item) => item.id),
        contains(activeId));
    expect((await repository.getActivePlans()).map((item) => item.id),
        isNot(contains(inactiveId)));
    expect((await repository.getAllPlans()).length, 2);
  });

  test('updates plan details and normalized currency', () async {
    final id = await repository.addPlan(plan());
    final existing = (await repository.getPlanById(id))!;

    await repository.updatePlan(
      existing.copyWith(
        name: 'Quarterly',
        durationDays: 90,
        priceMinorUnits: 1200000,
        currencyCode: 'usd',
      ),
    );

    final updated = (await repository.getPlanById(id))!;
    expect(updated.name, 'Quarterly');
    expect(updated.durationDays, 90);
    expect(updated.priceMinorUnits, 1200000);
    expect(updated.currencyCode, 'USD');
  });

  test('rejects invalid plan values', () async {
    await expectLater(
      repository.addPlan(plan(name: '  ')),
      throwsArgumentError,
    );
    await expectLater(
      repository.addPlan(plan(days: 0)),
      throwsArgumentError,
    );
    await expectLater(
      repository.addPlan(plan(price: -1)),
      throwsArgumentError,
    );
  });

  test('watches plan list updates', () async {
    await repository.addPlan(plan());

    await expectLater(
      repository.watchAllPlans(),
      emits(hasLength(1)),
    );
  });
}
