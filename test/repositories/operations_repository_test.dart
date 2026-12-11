import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_management_flutter/database/app_database.dart';
import 'package:gym_management_flutter/repositories/operations_repository.dart';

void main() {
  late AppDatabase database;
  late OperationsRepository repository;

  setUp(() {
    database = AppDatabase.forTesting(NativeDatabase.memory());
    repository = OperationsRepository(database);
  });

  tearDown(() async {
    await database.close();
  });

  test(
    'creates and updates equipment with purchase and warranty details',
    () async {
      final id = await repository.addEquipment(
        GymEquipmentCompanion.insert(
          name: 'Commercial treadmill',
          category: const Value('Cardio'),
          brand: const Value('FitCo'),
          purchaseDate: Value(DateTime(2026, 1, 10)),
          purchaseCostMinorUnits: const Value(8500000),
          warrantyEndDate: Value(DateTime(2028, 1, 10)),
        ),
      );

      var items = await repository.getEquipment();
      expect(items.single.id, id);
      expect(items.single.purchaseCostMinorUnits, 8500000);
      expect(items.single.warrantyEndDate, DateTime(2028, 1, 10));

      await repository.updateEquipment(
        items.single.copyWith(
          condition: 'fair',
          location: const Value('Floor 2'),
        ),
      );
      items = await repository.getEquipment();
      expect(items.single.condition, 'fair');
      expect(items.single.location, 'Floor 2');
    },
  );

  test(
    'rejects invalid equipment values and retired equipment maintenance',
    () async {
      expect(
        () =>
            repository.addEquipment(GymEquipmentCompanion.insert(name: '   ')),
        throwsStateError,
      );
      final id = await repository.addEquipment(
        GymEquipmentCompanion.insert(
          name: 'Old bike',
          status: const Value('retired'),
        ),
      );
      await expectLater(
        repository.addMaintenance(
          EquipmentMaintenanceCompanion.insert(
            equipmentId: id,
            maintenanceType: 'Repair',
            description: 'Replace belt',
            performedAt: DateTime(2026, 1, 1),
          ),
        ),
        throwsStateError,
      );
    },
  );

  test(
    'maintenance status updates equipment availability and stores costs',
    () async {
      final equipmentId = await repository.addEquipment(
        GymEquipmentCompanion.insert(name: 'Cable machine'),
      );
      final maintenanceId = await repository.addMaintenance(
        EquipmentMaintenanceCompanion.insert(
          equipmentId: equipmentId,
          maintenanceType: 'Repair',
          description: 'Replace cable',
          costMinorUnits: const Value(125000),
          performedBy: const Value('Service vendor'),
          performedAt: DateTime(2026, 2, 1),
          nextDueAt: Value(DateTime(2026, 8, 1)),
          status: const Value('in_progress'),
        ),
      );

      var equipment = (await repository.getEquipment()).single;
      expect(equipment.status, 'maintenance');
      final history = await repository.getMaintenance(equipmentId: equipmentId);
      expect(history.single.costMinorUnits, 125000);
      expect(history.single.id, maintenanceId);

      await repository.setMaintenanceStatus(maintenanceId, 'completed');
      equipment = (await repository.getEquipment()).single;
      expect(equipment.status, 'active');
    },
  );

  test(
    'reverting maintenance to scheduled restores equipment only when no other job is active',
    () async {
      final equipmentId = await repository.addEquipment(
        GymEquipmentCompanion.insert(name: 'Elliptical'),
      );
      final firstId = await repository.addMaintenance(
        EquipmentMaintenanceCompanion.insert(
          equipmentId: equipmentId,
          maintenanceType: 'Inspection',
          description: 'First inspection',
          performedAt: DateTime(2026, 3, 1),
          status: const Value('in_progress'),
        ),
      );
      final secondId = await repository.addMaintenance(
        EquipmentMaintenanceCompanion.insert(
          equipmentId: equipmentId,
          maintenanceType: 'Repair',
          description: 'Second repair',
          performedAt: DateTime(2026, 3, 2),
          status: const Value('in_progress'),
        ),
      );

      await repository.setMaintenanceStatus(firstId, 'scheduled');
      expect((await repository.getEquipment()).single.status, 'maintenance');

      await repository.setMaintenanceStatus(secondId, 'completed');
      expect((await repository.getEquipment()).single.status, 'active');
    },
  );

  test(
    'generates deduplicated membership, invoice, birthday, stock and maintenance reminders',
    () async {
      final memberId = await database
          .into(database.members)
          .insert(
            MembersCompanion.insert(
              memberCode: 'OPS-001',
              fullName: 'Ayesha Khan',
              phone: '03000000000',
              dateOfBirth: Value(DateTime(1995, 5, 4)),
              registrationDate: DateTime(2026, 1, 1),
            ),
          );
      final planId = await database
          .into(database.membershipPlans)
          .insert(
            MembershipPlansCompanion.insert(
              name: 'Monthly',
              durationDays: 30,
              priceMinorUnits: 500000,
            ),
          );
      final subscriptionId = await database
          .into(database.subscriptions)
          .insert(
            SubscriptionsCompanion.insert(
              memberId: memberId,
              planId: planId,
              startDate: DateTime(2026, 4, 5),
              endDate: DateTime(2026, 5, 5),
              priceMinorUnits: 500000,
            ),
          );
      await database
          .into(database.invoices)
          .insert(
            InvoicesCompanion.insert(
              invoiceNumber: 'OPS-INV-001',
              memberId: memberId,
              subscriptionId: subscriptionId,
              amountMinorUnits: 500000,
              dueAt: Value(DateTime(2026, 5, 3)),
            ),
          );
      await database
          .into(database.inventoryItems)
          .insert(
            InventoryItemsCompanion.insert(
              name: 'Protein bars',
              quantity: const Value(2),
              reorderLevel: const Value(5),
            ),
          );
      final equipmentId = await repository.addEquipment(
        GymEquipmentCompanion.insert(
          name: 'Rowing machine',
          warrantyEndDate: Value(DateTime(2026, 5, 7)),
        ),
      );
      await repository.addMaintenance(
        EquipmentMaintenanceCompanion.insert(
          equipmentId: equipmentId,
          maintenanceType: 'Service',
          description: 'Routine service',
          performedAt: DateTime(2026, 4, 1),
          nextDueAt: Value(DateTime(2026, 5, 6)),
        ),
      );

      final generated = await repository.generateSystemNotifications(
        now: DateTime(2026, 5, 1),
        lookaheadDays: 7,
      );
      expect(generated, 6);

      final reminders = await repository.getNotifications();
      expect(reminders.length, 6);
      expect(
        reminders.map((item) => item.notificationType).toSet(),
        containsAll({
          'membership_expiry',
          'payment_due',
          'birthday',
          'low_stock',
          'maintenance_due',
          'warranty_expiry',
        }),
      );

      expect(
        await repository.generateSystemNotifications(
          now: DateTime(2026, 5, 1),
          lookaheadDays: 7,
        ),
        0,
      );
      expect((await repository.getNotifications()).length, 6);
    },
  );

  test('custom reminders can be marked read and dismissed', () async {
    final id = await repository.createCustomReminder(
      title: 'Call equipment supplier',
      message: 'Ask for a service quotation',
      scheduledAt: DateTime(2026, 6, 1, 10),
    );
    expect((await repository.getNotifications(unreadOnly: true)).length, 1);

    await repository.markNotificationRead(id);
    expect((await repository.getNotifications(unreadOnly: true)), isEmpty);

    await repository.dismissNotification(id);
    expect(await repository.getNotifications(), isEmpty);
    expect(
      (await repository.getNotifications(
        includeDismissed: true,
      )).single.dismissedAt,
      isA<DateTime>(),
    );
  });

  test('rejects invalid reminder lookahead and empty custom title', () async {
    await expectLater(
      repository.generateSystemNotifications(lookaheadDays: 365),
      throwsStateError,
    );
    await expectLater(
      repository.createCustomReminder(
        title: ' ',
        message: '',
        scheduledAt: DateTime(2026),
      ),
      throwsStateError,
    );
  });
}
