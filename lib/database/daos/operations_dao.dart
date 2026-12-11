import 'package:drift/drift.dart';

import '../app_database.dart';

part 'operations_dao.g.dart';

@DriftAccessor(
  tables: [
    GymEquipment,
    EquipmentMaintenance,
    LocalNotifications,
    Members,
    Subscriptions,
    Invoices,
    InventoryItems,
  ],
)
class OperationsDao extends DatabaseAccessor<AppDatabase>
    with _$OperationsDaoMixin {
  OperationsDao(super.db);

  Future<List<GymEquipmentData>> getEquipment() {
    final query = select(gymEquipment)
      ..orderBy([
        (row) => OrderingTerm.asc(row.status),
        (row) => OrderingTerm.asc(row.name),
      ]);
    return query.get();
  }

  Future<GymEquipmentData?> getEquipmentById(int id) => (select(
    gymEquipment,
  )..where((row) => row.id.equals(id))).getSingleOrNull();

  Future<int> insertEquipment(GymEquipmentCompanion item) {
    final name = item.name.value.trim();
    if (name.isEmpty) throw StateError('Equipment name is required.');
    if (item.purchaseCostMinorUnits.present &&
        item.purchaseCostMinorUnits.value < 0) {
      throw StateError('Purchase cost cannot be negative.');
    }
    _validateEquipmentValues(
      condition: item.condition.present ? item.condition.value : 'good',
      status: item.status.present ? item.status.value : 'active',
    );
    return into(gymEquipment).insert(item.copyWith(name: Value(name)));
  }

  Future<bool> updateEquipment(GymEquipmentData item) {
    if (item.name.trim().isEmpty) {
      throw StateError('Equipment name is required.');
    }
    if (item.purchaseCostMinorUnits < 0) {
      throw StateError('Purchase cost cannot be negative.');
    }
    _validateEquipmentValues(condition: item.condition, status: item.status);
    return update(
      gymEquipment,
    ).replace(item.copyWith(name: item.name.trim(), updatedAt: DateTime.now()));
  }

  Future<int> setEquipmentStatus(int id, String status) {
    if (!const {'active', 'maintenance', 'retired'}.contains(status)) {
      throw StateError('Invalid equipment status.');
    }
    return (update(gymEquipment)..where((row) => row.id.equals(id))).write(
      GymEquipmentCompanion(
        status: Value(status),
        updatedAt: Value(DateTime.now()),
      ),
    );
  }

  void _validateEquipmentValues({
    required String condition,
    required String status,
  }) {
    if (!const {'excellent', 'good', 'fair', 'poor'}.contains(condition)) {
      throw StateError('Invalid equipment condition.');
    }
    if (!const {'active', 'maintenance', 'retired'}.contains(status)) {
      throw StateError('Invalid equipment status.');
    }
  }

  Future<List<EquipmentMaintenanceData>> getMaintenance({int? equipmentId}) {
    final query = select(equipmentMaintenance);
    if (equipmentId != null) {
      query.where((row) => row.equipmentId.equals(equipmentId));
    }
    query.orderBy([
      (row) => OrderingTerm.desc(row.performedAt),
      (row) => OrderingTerm.desc(row.id),
    ]);
    return query.get();
  }

  Future<int> insertMaintenance(
    EquipmentMaintenanceCompanion maintenance,
  ) async {
    if (maintenance.maintenanceType.value.trim().isEmpty ||
        maintenance.description.value.trim().isEmpty) {
      throw StateError('Maintenance type and description are required.');
    }
    if (maintenance.costMinorUnits.present &&
        maintenance.costMinorUnits.value < 0) {
      throw StateError('Maintenance cost cannot be negative.');
    }
    final equipment = await getEquipmentById(maintenance.equipmentId.value);
    if (equipment == null || equipment.status == 'retired') {
      throw StateError('Choose equipment that is not retired.');
    }
    return transaction(() async {
      final id = await into(equipmentMaintenance).insert(maintenance);
      if ((maintenance.status.present
              ? maintenance.status.value
              : 'scheduled') ==
          'in_progress') {
        await setEquipmentStatus(equipment.id, 'maintenance');
      }
      return id;
    });
  }

  Future<int> setMaintenanceStatus(int id, String status) async {
    if (!const {
      'scheduled',
      'in_progress',
      'completed',
      'cancelled',
    }.contains(status)) {
      throw StateError('Invalid maintenance status.');
    }
    final record = await (select(
      equipmentMaintenance,
    )..where((row) => row.id.equals(id))).getSingleOrNull();
    if (record == null) throw StateError('Maintenance record was not found.');
    return transaction(() async {
      final changed =
          await (update(equipmentMaintenance)
                ..where((row) => row.id.equals(id)))
              .write(EquipmentMaintenanceCompanion(status: Value(status)));
      final equipment = await getEquipmentById(record.equipmentId);
      if (equipment != null && equipment.status != 'retired') {
        if (status == 'in_progress') {
          await setEquipmentStatus(equipment.id, 'maintenance');
        } else {
          // Leaving in_progress (including reverting to scheduled) releases
          // the equipment only when no other maintenance job is active.
          final otherActive =
              await (select(equipmentMaintenance)..where(
                    (row) =>
                        row.equipmentId.equals(equipment.id) &
                        row.id.equals(id).not() &
                        row.status.equals('in_progress'),
                  ))
                  .get();
          if (otherActive.isEmpty) {
            await setEquipmentStatus(equipment.id, 'active');
          }
        }
      }
      return changed;
    });
  }

  Future<List<LocalNotification>> getNotifications({
    bool includeDismissed = false,
    bool unreadOnly = false,
  }) {
    final query = select(localNotifications);
    query.where((row) {
      Expression<bool> condition = const Constant(true);
      if (!includeDismissed) {
        condition = condition & row.dismissedAt.isNull();
      }
      if (unreadOnly) {
        condition = condition & row.readAt.isNull();
      }
      return condition;
    });
    query.orderBy([
      (row) => OrderingTerm.asc(row.readAt),
      (row) => OrderingTerm.asc(row.scheduledAt),
    ]);
    return query.get();
  }

  Future<int> createCustomReminder({
    required String title,
    required String message,
    required DateTime scheduledAt,
  }) async {
    final cleanTitle = title.trim();
    if (cleanTitle.isEmpty) throw StateError('Reminder title is required.');
    final key = 'custom:${DateTime.now().microsecondsSinceEpoch}';
    return into(localNotifications).insert(
      LocalNotificationsCompanion.insert(
        uniqueKey: key,
        notificationType: 'custom',
        title: cleanTitle,
        message: message.trim(),
        scheduledAt: scheduledAt,
      ),
    );
  }

  Future<int> markNotificationRead(int id) =>
      (update(localNotifications)..where((row) => row.id.equals(id))).write(
        LocalNotificationsCompanion(readAt: Value(DateTime.now())),
      );

  Future<int> dismissNotification(int id) =>
      (update(localNotifications)..where((row) => row.id.equals(id))).write(
        LocalNotificationsCompanion(
          dismissedAt: Value(DateTime.now()),
          readAt: Value(DateTime.now()),
        ),
      );

  Future<int> generateSystemNotifications({
    DateTime? now,
    int lookaheadDays = 7,
  }) async {
    if (lookaheadDays < 0 || lookaheadDays > 90) {
      throw StateError('Reminder look-ahead must be between 0 and 90 days.');
    }
    final current = now ?? DateTime.now();
    final today = DateTime(current.year, current.month, current.day);
    final windowStart = today.subtract(const Duration(days: 7));
    final horizon = today.add(Duration(days: lookaheadDays));
    var created = 0;

    return transaction(() async {
      final subscriptionsDue =
          await (select(subscriptions).join([
                innerJoin(
                  members,
                  members.id.equalsExp(subscriptions.memberId),
                ),
              ])..where(
                subscriptions.status.equals('active') &
                    subscriptions.endDate.isBiggerOrEqualValue(windowStart) &
                    subscriptions.endDate.isSmallerOrEqualValue(horizon),
              ))
              .get();
      for (final row in subscriptionsDue) {
        final subscription = row.readTable(subscriptions);
        final member = row.readTable(members);
        final date = _dateKey(subscription.endDate);
        created += await _insertIfMissing(
          uniqueKey: 'subscription:${subscription.id}:$date',
          type: 'membership_expiry',
          title: 'Membership expiring',
          message:
              '${member.fullName} — membership ends on ${_displayDate(subscription.endDate)}.',
          scheduledAt: subscription.endDate,
          entityType: 'subscription',
          entityId: subscription.id,
        );
      }

      final invoicesDue =
          await (select(invoices).join([
                innerJoin(members, members.id.equalsExp(invoices.memberId)),
              ])..where(
                invoices.status.isNotIn(['paid', 'cancelled']) &
                    invoices.dueAt.isNotNull() &
                    invoices.dueAt.isSmallerOrEqualValue(horizon),
              ))
              .get();
      for (final row in invoicesDue) {
        final invoice = row.readTable(invoices);
        final member = row.readTable(members);
        final dueAt = invoice.dueAt!;
        created += await _insertIfMissing(
          uniqueKey: 'invoice:${invoice.id}:${_dateKey(dueAt)}',
          type: 'payment_due',
          title: 'Invoice payment due',
          message:
              '${invoice.invoiceNumber} for ${member.fullName} is due ${_displayDate(dueAt)}.',
          scheduledAt: dueAt,
          entityType: 'invoice',
          entityId: invoice.id,
        );
      }

      final activeMembers =
          await (select(members)..where(
                (row) =>
                    row.status.equals('active') & row.dateOfBirth.isNotNull(),
              ))
              .get();
      for (final member in activeMembers) {
        final birthday = _nextBirthday(member.dateOfBirth!, today);
        if (!birthday.isAfter(horizon)) {
          created += await _insertIfMissing(
            uniqueKey: 'birthday:${member.id}:${birthday.year}',
            type: 'birthday',
            title: 'Member birthday',
            message:
                'Wish ${member.fullName} a happy birthday on ${_displayDate(birthday)}.',
            scheduledAt: birthday,
            entityType: 'member',
            entityId: member.id,
          );
        }
      }

      final lowStockItems =
          await (select(inventoryItems)..where(
                (row) =>
                    row.isActive.equals(true) &
                    row.reorderLevel.isBiggerThanValue(0) &
                    row.quantity.isSmallerOrEqual(row.reorderLevel),
              ))
              .get();
      for (final item in lowStockItems) {
        created += await _insertIfMissing(
          uniqueKey: 'low_stock:${item.id}:${_dateKey(today)}',
          type: 'low_stock',
          title: 'Low inventory stock',
          message:
              '${item.name}: ${item.quantity} ${item.unit} remaining (reorder at ${item.reorderLevel}).',
          scheduledAt: today,
          entityType: 'inventory_item',
          entityId: item.id,
        );
      }

      final warrantiesDue =
          await (select(gymEquipment)..where(
                (row) =>
                    row.status.equals('retired').not() &
                    row.warrantyEndDate.isNotNull() &
                    row.warrantyEndDate.isBiggerOrEqualValue(windowStart) &
                    row.warrantyEndDate.isSmallerOrEqualValue(horizon),
              ))
              .get();
      for (final item in warrantiesDue) {
        final warrantyEnd = item.warrantyEndDate!;
        created += await _insertIfMissing(
          uniqueKey: 'warranty:${item.id}:${_dateKey(warrantyEnd)}',
          type: 'warranty_expiry',
          title: 'Equipment warranty ending',
          message:
              '${item.name} warranty ends on ${_displayDate(warrantyEnd)}.',
          scheduledAt: warrantyEnd,
          entityType: 'equipment',
          entityId: item.id,
        );
      }

      final maintenanceDue =
          await (select(equipmentMaintenance).join([
                innerJoin(
                  gymEquipment,
                  gymEquipment.id.equalsExp(equipmentMaintenance.equipmentId),
                ),
              ])..where(
                equipmentMaintenance.status.isIn(['scheduled', 'in_progress']) &
                    equipmentMaintenance.nextDueAt.isNotNull() &
                    equipmentMaintenance.nextDueAt.isSmallerOrEqualValue(
                      horizon,
                    ) &
                    gymEquipment.status.equals('retired').not(),
              ))
              .get();
      for (final row in maintenanceDue) {
        final maintenance = row.readTable(equipmentMaintenance);
        final equipment = row.readTable(gymEquipment);
        final dueAt = maintenance.nextDueAt!;
        created += await _insertIfMissing(
          uniqueKey: 'maintenance:${maintenance.id}:${_dateKey(dueAt)}',
          type: 'maintenance_due',
          title: 'Equipment maintenance due',
          message:
              '${equipment.name}: ${maintenance.maintenanceType} due ${_displayDate(dueAt)}.',
          scheduledAt: dueAt,
          entityType: 'equipment_maintenance',
          entityId: maintenance.id,
        );
      }
      return created;
    });
  }

  Future<int> _insertIfMissing({
    required String uniqueKey,
    required String type,
    required String title,
    required String message,
    required DateTime scheduledAt,
    required String entityType,
    required int entityId,
  }) async {
    final existing = await (select(
      localNotifications,
    )..where((row) => row.uniqueKey.equals(uniqueKey))).getSingleOrNull();
    if (existing != null) return 0;
    await into(localNotifications).insert(
      LocalNotificationsCompanion.insert(
        uniqueKey: uniqueKey,
        notificationType: type,
        title: title,
        message: message,
        scheduledAt: scheduledAt,
        entityType: Value(entityType),
        entityId: Value(entityId),
      ),
    );
    return 1;
  }

  DateTime _nextBirthday(DateTime dateOfBirth, DateTime today) {
    DateTime dateInYear(int year) {
      final isLeapYear = year % 4 == 0 && (year % 100 != 0 || year % 400 == 0);
      final day = dateOfBirth.month == 2 && dateOfBirth.day == 29 && !isLeapYear
          ? 28
          : dateOfBirth.day;
      return DateTime(year, dateOfBirth.month, day);
    }

    final thisYear = dateInYear(today.year);
    return thisYear.isBefore(today) ? dateInYear(today.year + 1) : thisYear;
  }

  String _dateKey(DateTime value) =>
      '${value.year.toString().padLeft(4, '0')}-${value.month.toString().padLeft(2, '0')}-${value.day.toString().padLeft(2, '0')}';

  String _displayDate(DateTime value) =>
      '${value.day.toString().padLeft(2, '0')}/${value.month.toString().padLeft(2, '0')}/${value.year}';
}
