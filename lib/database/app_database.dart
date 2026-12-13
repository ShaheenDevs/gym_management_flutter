import 'package:flutter/foundation.dart';

import 'package:drift/drift.dart';

import 'app_database_connection.dart';
import 'daos/member_dao.dart';
import 'daos/membership_plan_dao.dart';
import 'daos/subscription_dao.dart';
import 'daos/payment_dao.dart';
import 'daos/attendance_dao.dart';
import 'daos/staff_dao.dart';
import 'daos/fitness_dao.dart';
import 'daos/business_dao.dart';
import 'daos/operations_dao.dart';

part 'app_database.g.dart';

class UserAccounts extends Table {
  IntColumn get id => integer().autoIncrement()();

  TextColumn get username => text().unique()();

  TextColumn get email => text().nullable()();

  BoolColumn get isSignedIn => boolean().withDefault(const Constant(false))();

  IntColumn get failedLoginAttempts =>
      integer().withDefault(const Constant(0))();

  DateTimeColumn get lockedUntil => dateTime().nullable()();

  TextColumn get displayName => text()();

  TextColumn get passwordHash => text()();

  TextColumn get passwordSalt => text()();

  BoolColumn get mustChangePassword =>
      boolean().withDefault(const Constant(false))();

  TextColumn get role => text().withDefault(const Constant('staff'))();

  BoolColumn get isActive => boolean().withDefault(const Constant(true))();

  DateTimeColumn get createdAt => dateTime().clientDefault(DateTime.now)();

  DateTimeColumn get updatedAt => dateTime().clientDefault(DateTime.now)();
}

@TableIndex(name: 'security_activity_occurred_idx', columns: {#occurredAt})
class SecurityActivityLogs extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get accountId => integer().nullable().references(
    UserAccounts,
    #id,
    onDelete: KeyAction.setNull,
  )();
  TextColumn get username => text()();
  TextColumn get eventType => text()();
  TextColumn get details => text().nullable()();
  DateTimeColumn get occurredAt => dateTime().clientDefault(DateTime.now)();
}

class GymSettings extends Table {
  IntColumn get id => integer().autoIncrement()();

  TextColumn get gymName => text().withDefault(const Constant('My Gym'))();

  TextColumn get phone => text().nullable()();

  TextColumn get email => text().nullable()();

  TextColumn get address => text().nullable()();

  TextColumn get currencyCode => text().withDefault(const Constant('PKR'))();

  TextColumn get themeMode => text().withDefault(const Constant('system'))();

  IntColumn get sessionTimeoutMinutes =>
      integer().withDefault(const Constant(5))();

  IntColumn get securityLogRetentionDays =>
      integer().withDefault(const Constant(365))();

  DateTimeColumn get createdAt => dateTime().clientDefault(DateTime.now)();

  DateTimeColumn get updatedAt => dateTime().clientDefault(DateTime.now)();
}

class DashboardShortcutPreferences extends Table {
  IntColumn get id => integer()();

  TextColumn get shortcutIds =>
      text().withDefault(const Constant('members,attendance,payments,plans'))();

  DateTimeColumn get updatedAt => dateTime().clientDefault(DateTime.now)();

  @override
  Set<Column> get primaryKey => {id};
}

@TableIndex(name: 'members_full_name_idx', columns: {#fullName})
@TableIndex(name: 'members_phone_idx', columns: {#phone})
class Members extends Table {
  IntColumn get id => integer().autoIncrement()();

  TextColumn get memberCode => text().unique()();

  TextColumn get fullName => text()();

  TextColumn get phone => text()();

  TextColumn get email => text().nullable()();

  TextColumn get address => text().nullable()();

  TextColumn get gender => text().nullable()();

  DateTimeColumn get dateOfBirth => dateTime().nullable()();

  TextColumn get emergencyContactName => text().nullable()();

  TextColumn get emergencyContactPhone => text().nullable()();

  TextColumn get photoPath => text().nullable()();

  TextColumn get status => text().withDefault(const Constant('active'))();

  TextColumn get notes => text().nullable()();

  DateTimeColumn get registrationDate => dateTime()();

  DateTimeColumn get createdAt => dateTime().clientDefault(DateTime.now)();

  DateTimeColumn get updatedAt => dateTime().clientDefault(DateTime.now)();
}

class MembershipPlans extends Table {
  IntColumn get id => integer().autoIncrement()();

  TextColumn get name => text()();

  TextColumn get description => text().nullable()();

  IntColumn get durationDays => integer()();

  IntColumn get priceMinorUnits => integer()();

  TextColumn get currencyCode => text().withDefault(const Constant('PKR'))();

  BoolColumn get isActive => boolean().withDefault(const Constant(true))();

  DateTimeColumn get createdAt => dateTime().clientDefault(DateTime.now)();

  DateTimeColumn get updatedAt => dateTime().clientDefault(DateTime.now)();
}

@TableIndex(name: 'subscriptions_end_date_idx', columns: {#endDate})
@TableIndex(name: 'subscriptions_status_idx', columns: {#status})
class Subscriptions extends Table {
  IntColumn get id => integer().autoIncrement()();

  IntColumn get memberId =>
      integer().references(Members, #id, onDelete: KeyAction.restrict)();

  IntColumn get planId => integer().references(
    MembershipPlans,
    #id,
    onDelete: KeyAction.restrict,
  )();

  IntColumn get renewedFromSubscriptionId => integer().nullable().references(
    Subscriptions,
    #id,
    onDelete: KeyAction.setNull,
  )();

  DateTimeColumn get startDate => dateTime()();

  DateTimeColumn get endDate => dateTime()();

  TextColumn get status => text().withDefault(const Constant('active'))();

  IntColumn get priceMinorUnits => integer()();

  IntColumn get discountMinorUnits =>
      integer().withDefault(const Constant(0))();

  DateTimeColumn get createdAt => dateTime().clientDefault(DateTime.now)();

  DateTimeColumn get updatedAt => dateTime().clientDefault(DateTime.now)();
}

class Invoices extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get invoiceNumber => text().unique()();
  IntColumn get memberId =>
      integer().references(Members, #id, onDelete: KeyAction.restrict)();
  IntColumn get subscriptionId =>
      integer().references(Subscriptions, #id, onDelete: KeyAction.restrict)();
  IntColumn get amountMinorUnits => integer()();
  IntColumn get discountMinorUnits =>
      integer().withDefault(const Constant(0))();
  TextColumn get status => text().withDefault(const Constant('unpaid'))();
  DateTimeColumn get issuedAt => dateTime().clientDefault(DateTime.now)();
  DateTimeColumn get dueAt => dateTime().nullable()();
  DateTimeColumn get createdAt => dateTime().clientDefault(DateTime.now)();
}

@TableIndex(name: 'payments_paid_at_idx', columns: {#paidAt})
class Payments extends Table {
  IntColumn get id => integer().autoIncrement()();

  IntColumn get memberId =>
      integer().references(Members, #id, onDelete: KeyAction.restrict)();

  IntColumn get invoiceId => integer().nullable().references(
    Invoices,
    #id,
    onDelete: KeyAction.setNull,
  )();

  TextColumn get receiptNumber => text().nullable()();

  IntColumn get subscriptionId => integer().nullable().references(
    Subscriptions,
    #id,
    onDelete: KeyAction.setNull,
  )();

  IntColumn get amountMinorUnits => integer()();

  TextColumn get paymentMethod => text().withDefault(const Constant('cash'))();

  TextColumn get status => text().withDefault(const Constant('completed'))();

  TextColumn get reference => text().nullable()();

  TextColumn get notes => text().nullable()();

  DateTimeColumn get paidAt => dateTime().clientDefault(DateTime.now)();

  DateTimeColumn get createdAt => dateTime().clientDefault(DateTime.now)();
}

@TableIndex(name: 'refunds_payment_idx', columns: {#paymentId})
class Refunds extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get paymentId =>
      integer().references(Payments, #id, onDelete: KeyAction.restrict)();
  IntColumn get amountMinorUnits => integer()();
  TextColumn get reason => text()();
  DateTimeColumn get processedAt => dateTime().clientDefault(DateTime.now)();
  DateTimeColumn get createdAt => dateTime().clientDefault(DateTime.now)();
}

@TableIndex(name: 'attendance_check_in_idx', columns: {#checkInAt})
class AttendanceRecords extends Table {
  IntColumn get id => integer().autoIncrement()();

  IntColumn get memberId =>
      integer().references(Members, #id, onDelete: KeyAction.restrict)();

  DateTimeColumn get checkInAt => dateTime().clientDefault(DateTime.now)();

  DateTimeColumn get checkOutAt => dateTime().nullable()();

  TextColumn get source => text().withDefault(const Constant('manual'))();

  TextColumn get notes => text().nullable()();
}

class WorkoutPlans extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text()();
  TextColumn get description => text().nullable()();
  BoolColumn get isActive => boolean().withDefault(const Constant(true))();
  DateTimeColumn get createdAt => dateTime().clientDefault(DateTime.now)();
  DateTimeColumn get updatedAt => dateTime().clientDefault(DateTime.now)();
}

@TableIndex(
  name: 'workout_exercises_plan_day_idx',
  columns: {#workoutPlanId, #dayNumber},
)
class WorkoutExercises extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get workoutPlanId =>
      integer().references(WorkoutPlans, #id, onDelete: KeyAction.cascade)();
  IntColumn get dayNumber => integer()();
  TextColumn get exerciseName => text()();
  IntColumn get sets => integer()();
  IntColumn get reps => integer()();
  IntColumn get restSeconds => integer().withDefault(const Constant(60))();
  IntColumn get sortOrder => integer().withDefault(const Constant(0))();
  TextColumn get notes => text().nullable()();
}

class DietPlans extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text()();
  TextColumn get description => text().nullable()();
  IntColumn get dailyCalorieTarget => integer().nullable()();
  BoolColumn get isActive => boolean().withDefault(const Constant(true))();
  DateTimeColumn get createdAt => dateTime().clientDefault(DateTime.now)();
  DateTimeColumn get updatedAt => dateTime().clientDefault(DateTime.now)();
}

class DietMeals extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get dietPlanId =>
      integer().references(DietPlans, #id, onDelete: KeyAction.cascade)();
  IntColumn get dayNumber => integer()();
  TextColumn get mealType => text()();
  TextColumn get mealName => text()();
  TextColumn get description => text().nullable()();
  IntColumn get calories => integer().nullable()();
  IntColumn get sortOrder => integer().withDefault(const Constant(0))();
}

class MemberFitnessPlans extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get memberId =>
      integer().references(Members, #id, onDelete: KeyAction.restrict)();
  IntColumn get workoutPlanId => integer().nullable().references(
    WorkoutPlans,
    #id,
    onDelete: KeyAction.setNull,
  )();
  IntColumn get dietPlanId => integer().nullable().references(
    DietPlans,
    #id,
    onDelete: KeyAction.setNull,
  )();
  DateTimeColumn get startDate => dateTime()();
  DateTimeColumn get endDate => dateTime().nullable()();
  TextColumn get status => text().withDefault(const Constant('active'))();
  DateTimeColumn get createdAt => dateTime().clientDefault(DateTime.now)();
}

class FitnessProgressRecords extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get memberId =>
      integer().references(Members, #id, onDelete: KeyAction.restrict)();
  DateTimeColumn get recordedAt => dateTime().clientDefault(DateTime.now)();
  RealColumn get weightKg => real().nullable()();
  RealColumn get bodyFatPercent => real().nullable()();
  RealColumn get chestCm => real().nullable()();
  RealColumn get waistCm => real().nullable()();
  RealColumn get hipsCm => real().nullable()();
  RealColumn get armsCm => real().nullable()();
  RealColumn get thighsCm => real().nullable()();
  TextColumn get notes => text().nullable()();
}

class StaffProfiles extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get fullName => text()();
  TextColumn get staffType => text()(); // trainer or staff
  TextColumn get designation => text()();
  TextColumn get phone => text()();
  TextColumn get email => text().nullable()();
  IntColumn get monthlySalaryMinorUnits =>
      integer().withDefault(const Constant(0))();
  DateTimeColumn get joiningDate => dateTime()();
  TextColumn get status => text().withDefault(const Constant('active'))();
  TextColumn get notes => text().nullable()();
  DateTimeColumn get createdAt => dateTime().clientDefault(DateTime.now)();
  DateTimeColumn get updatedAt => dateTime().clientDefault(DateTime.now)();
}

@TableIndex(
  name: 'staff_schedules_staff_start_idx',
  columns: {#staffId, #startAt},
)
class StaffSchedules extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get staffId =>
      integer().references(StaffProfiles, #id, onDelete: KeyAction.restrict)();
  TextColumn get title => text()();
  DateTimeColumn get startAt => dateTime()();
  DateTimeColumn get endAt => dateTime()();
  TextColumn get status => text().withDefault(const Constant('scheduled'))();
  TextColumn get notes => text().nullable()();
  DateTimeColumn get createdAt => dateTime().clientDefault(DateTime.now)();
}

@TableIndex(name: 'staff_salary_staff_paid_idx', columns: {#staffId, #paidAt})
class StaffSalaryPayments extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get staffId =>
      integer().references(StaffProfiles, #id, onDelete: KeyAction.restrict)();
  DateTimeColumn get periodStart => dateTime()();
  DateTimeColumn get periodEnd => dateTime()();
  IntColumn get amountMinorUnits => integer()();
  TextColumn get paymentMethod => text().withDefault(const Constant('cash'))();
  TextColumn get reference => text().nullable()();
  TextColumn get notes => text().nullable()();
  DateTimeColumn get paidAt => dateTime().clientDefault(DateTime.now)();
  DateTimeColumn get createdAt => dateTime().clientDefault(DateTime.now)();
}

class RecurringExpenseTemplates extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get categoryId => integer().nullable().references(
    ExpenseCategories,
    #id,
    onDelete: KeyAction.setNull,
  )();
  TextColumn get title => text()();
  IntColumn get amountMinorUnits => integer()();
  TextColumn get paymentMethod => text().withDefault(const Constant('cash'))();
  TextColumn get vendor => text().nullable()();
  TextColumn get notes => text().nullable()();
  TextColumn get frequency => text()();
  DateTimeColumn get nextDueAt => dateTime()();
  IntColumn get dayOfMonth => integer().withDefault(const Constant(1))();
  BoolColumn get isActive => boolean().withDefault(const Constant(true))();
  DateTimeColumn get createdAt => dateTime().clientDefault(DateTime.now)();
}

class ExpenseCategories extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text().unique()();
  BoolColumn get isActive => boolean().withDefault(const Constant(true))();
  DateTimeColumn get createdAt => dateTime().clientDefault(DateTime.now)();
}

@TableIndex(name: 'expenses_date_idx', columns: {#spentAt})
class Expenses extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get categoryId => integer().nullable().references(
    ExpenseCategories,
    #id,
    onDelete: KeyAction.setNull,
  )();
  IntColumn get recurringTemplateId => integer().nullable().references(
    RecurringExpenseTemplates,
    #id,
    onDelete: KeyAction.setNull,
  )();
  TextColumn get title => text()();
  IntColumn get amountMinorUnits => integer()();
  TextColumn get paymentMethod => text().withDefault(const Constant('cash'))();
  TextColumn get vendor => text().nullable()();
  TextColumn get notes => text().nullable()();
  DateTimeColumn get spentAt => dateTime().clientDefault(DateTime.now)();
  DateTimeColumn get createdAt => dateTime().clientDefault(DateTime.now)();
}

@TableIndex(name: 'income_entries_date_idx', columns: {#receivedAt})
class IncomeEntries extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get title => text()();
  TextColumn get incomeType => text().withDefault(const Constant('other'))();
  IntColumn get amountMinorUnits => integer()();
  TextColumn get paymentMethod => text().withDefault(const Constant('cash'))();
  IntColumn get memberId => integer().nullable().references(
    Members,
    #id,
    onDelete: KeyAction.setNull,
  )();
  TextColumn get reference => text().nullable()();
  TextColumn get notes => text().nullable()();
  DateTimeColumn get receivedAt => dateTime().clientDefault(DateTime.now)();
  DateTimeColumn get createdAt => dateTime().clientDefault(DateTime.now)();
}

class InventoryItems extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text().unique()();
  TextColumn get unit => text().withDefault(const Constant('pcs'))();
  IntColumn get quantity => integer().withDefault(const Constant(0))();
  IntColumn get reorderLevel => integer().withDefault(const Constant(0))();
  IntColumn get costPerUnitMinorUnits =>
      integer().withDefault(const Constant(0))();
  IntColumn get sellingPriceMinorUnits =>
      integer().withDefault(const Constant(0))();
  BoolColumn get isActive => boolean().withDefault(const Constant(true))();
  DateTimeColumn get updatedAt => dateTime().clientDefault(DateTime.now)();
}

class InventoryMovements extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get itemId =>
      integer().references(InventoryItems, #id, onDelete: KeyAction.restrict)();
  IntColumn get quantityChange => integer()();
  TextColumn get movementType => text()();
  TextColumn get notes => text().nullable()();
  IntColumn get costOfGoodsSoldMinorUnits => integer().nullable()();
  IntColumn get purchaseCostTotalMinorUnits => integer().nullable()();
  DateTimeColumn get occurredAt => dateTime().clientDefault(DateTime.now)();
}

class GymEquipment extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text()();
  TextColumn get category => text().withDefault(const Constant('General'))();
  TextColumn get brand => text().nullable()();
  TextColumn get model => text().nullable()();
  TextColumn get serialNumber => text().nullable()();
  DateTimeColumn get purchaseDate => dateTime().nullable()();
  IntColumn get purchaseCostMinorUnits =>
      integer().withDefault(const Constant(0))();
  DateTimeColumn get warrantyEndDate => dateTime().nullable()();
  TextColumn get condition => text().withDefault(const Constant('good'))();
  TextColumn get status => text().withDefault(const Constant('active'))();
  TextColumn get location => text().nullable()();
  TextColumn get notes => text().nullable()();
  DateTimeColumn get createdAt => dateTime().clientDefault(DateTime.now)();
  DateTimeColumn get updatedAt => dateTime().clientDefault(DateTime.now)();
}

@TableIndex(
  name: 'equipment_maintenance_equipment_date_idx',
  columns: {#equipmentId, #performedAt},
)
class EquipmentMaintenance extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get equipmentId =>
      integer().references(GymEquipment, #id, onDelete: KeyAction.restrict)();
  TextColumn get maintenanceType => text()();
  TextColumn get description => text()();
  IntColumn get costMinorUnits => integer().withDefault(const Constant(0))();
  TextColumn get performedBy => text().nullable()();
  DateTimeColumn get performedAt => dateTime()();
  DateTimeColumn get nextDueAt => dateTime().nullable()();
  TextColumn get status => text().withDefault(const Constant('scheduled'))();
  DateTimeColumn get createdAt => dateTime().clientDefault(DateTime.now)();
}

@TableIndex(name: 'local_notifications_scheduled_idx', columns: {#scheduledAt})
class LocalNotifications extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get uniqueKey => text().unique()();
  TextColumn get notificationType => text()();
  TextColumn get title => text()();
  TextColumn get message => text()();
  DateTimeColumn get scheduledAt => dateTime()();
  TextColumn get entityType => text().nullable()();
  IntColumn get entityId => integer().nullable()();
  DateTimeColumn get readAt => dateTime().nullable()();
  DateTimeColumn get dismissedAt => dateTime().nullable()();
  DateTimeColumn get createdAt => dateTime().clientDefault(DateTime.now)();
}

@DriftDatabase(
  daos: [
    MemberDao,
    MembershipPlanDao,
    SubscriptionDao,
    PaymentDao,
    AttendanceDao,
    StaffDao,
    FitnessDao,
    BusinessDao,
    OperationsDao,
  ],
  tables: [
    UserAccounts,
    SecurityActivityLogs,
    GymSettings,
    DashboardShortcutPreferences,
    Members,
    MembershipPlans,
    Subscriptions,
    Invoices,
    Payments,
    AttendanceRecords,
    Refunds,
    StaffProfiles,
    StaffSchedules,
    StaffSalaryPayments,
    WorkoutPlans,
    WorkoutExercises,
    DietPlans,
    DietMeals,
    MemberFitnessPlans,
    FitnessProgressRecords,
    ExpenseCategories,
    RecurringExpenseTemplates,
    Expenses,
    IncomeEntries,
    InventoryItems,
    InventoryMovements,
    GymEquipment,
    EquipmentMaintenance,
    LocalNotifications,
  ],
)
class AppDatabase extends _$AppDatabase {
  static const int currentSchemaVersion = 19;
  static String? _configuredEncryptionKey;

  static void configureEncryptionKey(String key) {
    _configuredEncryptionKey = key;
  }

  AppDatabase()
    : encryptionKey = _configuredEncryptionKey,
      super(_openConnection(_configuredEncryptionKey));

  @visibleForTesting
  AppDatabase.forTesting(super.executor, {this.encryptionKey});

  final String? encryptionKey;

  @override
  int get schemaVersion => currentSchemaVersion;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (Migrator migrator) async {
      await migrator.createAll();
    },
    onUpgrade: (Migrator migrator, int from, int to) async {
      if (from < 2) {
        await migrator.createTable(userAccounts);
      }
      if (from < 3) {
        await migrator.createTable(invoices);
        await migrator.addColumn(payments, payments.invoiceId);
        await migrator.addColumn(payments, payments.receiptNumber);
      }
      if (from < 4) {
        await migrator.createTable(refunds);
      }
      if (from < 5) {
        await migrator.addColumn(
          subscriptions,
          subscriptions.renewedFromSubscriptionId,
        );
      }
      if (from < 6) {
        await migrator.createTable(staffProfiles);
        await migrator.createTable(staffSchedules);
        await migrator.createTable(staffSalaryPayments);
      }
      if (from < 7) {
        await migrator.createTable(workoutPlans);
        await migrator.createTable(workoutExercises);
        await migrator.createTable(dietPlans);
        await migrator.createTable(dietMeals);
        await migrator.createTable(memberFitnessPlans);
        await migrator.createTable(fitnessProgressRecords);
      }
      if (from < 8) {
        await migrator.createTable(expenseCategories);
        await migrator.createTable(recurringExpenseTemplates);
        await migrator.createTable(expenses);
        await migrator.createTable(incomeEntries);
        await migrator.createTable(inventoryItems);
        await migrator.createTable(inventoryMovements);
      }
      if (from >= 8 && from < 9) {
        await migrator.addColumn(expenses, expenses.recurringTemplateId);
        await migrator.addColumn(
          inventoryMovements,
          inventoryMovements.costOfGoodsSoldMinorUnits,
        );
      }
      if (from >= 8 && from < 10) {
        await migrator.addColumn(
          inventoryMovements,
          inventoryMovements.purchaseCostTotalMinorUnits,
        );
      }
      if (from < 11) {
        await migrator.createTable(gymEquipment);
        await migrator.createTable(equipmentMaintenance);
        await migrator.createTable(localNotifications);
      }
      if (from >= 2 && from < 12) {
        await migrator.addColumn(userAccounts, userAccounts.email);
        await migrator.addColumn(userAccounts, userAccounts.isSignedIn);
      }
      if (from < 13) {
        await migrator.createTable(dashboardShortcutPreferences);
      }
      if (from >= 2 && from < 14) {
        await migrator.addColumn(
          userAccounts,
          userAccounts.failedLoginAttempts,
        );
        await migrator.addColumn(userAccounts, userAccounts.lockedUntil);
      }
      if (from < 15) {
        await migrator.createTable(securityActivityLogs);
      }
      if (from < 16) {
        await migrator.addColumn(
          gymSettings,
          gymSettings.sessionTimeoutMinutes,
        );
      }
      if (from >= 2 && from < 17) {
        await migrator.addColumn(userAccounts, userAccounts.mustChangePassword);
      }
      if (from < 18) {
        await migrator.addColumn(
          gymSettings,
          gymSettings.securityLogRetentionDays,
        );
      }
      if (from < 19) {
        await migrator.addColumn(gymSettings, gymSettings.themeMode);
      }
    },
    beforeOpen: (OpeningDetails details) async {
      await customStatement('PRAGMA foreign_keys = ON');
    },
  );
}

LazyDatabase _openConnection(String? encryptionKey) {
  return openDatabaseConnection(encryptionKey: encryptionKey);
}
