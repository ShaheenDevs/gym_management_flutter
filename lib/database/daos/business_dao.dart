import 'package:drift/drift.dart';

import '../app_database.dart';

part 'business_dao.g.dart';

@DriftAccessor(
  tables: [
    ExpenseCategories,
    RecurringExpenseTemplates,
    Expenses,
    IncomeEntries,
    InventoryItems,
    InventoryMovements,
  ],
)
class BusinessDao extends DatabaseAccessor<AppDatabase>
    with _$BusinessDaoMixin {
  BusinessDao(super.db);

  Future<List<ExpenseCategory>> getExpenseCategories() => (select(
    expenseCategories,
  )..orderBy([(t) => OrderingTerm.asc(t.name)])).get();

  Future<int> addExpenseCategory(String name) {
    if (name.trim().isEmpty) throw StateError('Category name is required.');
    return into(
      expenseCategories,
    ).insert(ExpenseCategoriesCompanion.insert(name: name.trim()));
  }

  Future<List<RecurringExpenseTemplate>> getRecurringExpenseTemplates() =>
      (select(
        recurringExpenseTemplates,
      )..orderBy([(t) => OrderingTerm.asc(t.nextDueAt)])).get();

  Future<int> addRecurringExpenseTemplate(
    RecurringExpenseTemplatesCompanion template,
  ) {
    const frequencies = {'weekly', 'monthly', 'quarterly', 'yearly'};
    if (template.title.value.trim().isEmpty ||
        template.amountMinorUnits.value <= 0 ||
        !frequencies.contains(template.frequency.value)) {
      throw StateError(
        'A title, positive amount and valid frequency are required.',
      );
    }
    return into(recurringExpenseTemplates).insert(template);
  }

  Future<int> processDueRecurringExpenses({DateTime? through}) async {
    final cutoff = through ?? DateTime.now();
    return transaction(() async {
      final due =
          await (select(recurringExpenseTemplates)..where(
                (t) =>
                    t.isActive.equals(true) &
                    t.nextDueAt.isSmallerOrEqualValue(cutoff),
              ))
              .get();
      var created = 0;
      for (final template in due) {
        var nextDue = template.nextDueAt;
        while (!nextDue.isAfter(cutoff)) {
          await into(expenses).insert(
            ExpensesCompanion.insert(
              categoryId: Value.absentIfNull(template.categoryId),
              recurringTemplateId: Value(template.id),
              title: template.title,
              amountMinorUnits: template.amountMinorUnits,
              paymentMethod: Value(template.paymentMethod),
              vendor: Value.absentIfNull(template.vendor),
              notes: Value.absentIfNull(template.notes),
              spentAt: Value(nextDue),
            ),
          );
          nextDue = _nextOccurrence(
            nextDue,
            template.frequency,
            template.dayOfMonth,
          );
          created++;
        }
        await (update(
          recurringExpenseTemplates,
        )..where((t) => t.id.equals(template.id))).write(
          RecurringExpenseTemplatesCompanion(nextDueAt: Value(nextDue)),
        );
      }
      return created;
    });
  }

  Future<void> setRecurringExpenseActive(int id, bool active) =>
      (update(recurringExpenseTemplates)..where((t) => t.id.equals(id))).write(
        RecurringExpenseTemplatesCompanion(isActive: Value(active)),
      );

  DateTime _nextOccurrence(DateTime current, String frequency, int dayOfMonth) {
    final monthOffset = frequency == 'quarterly' ? 3 : 1;
    if (frequency == 'weekly') return current.add(const Duration(days: 7));
    if (frequency == 'monthly' || frequency == 'quarterly') {
      final targetMonth = current.month + monthOffset;
      final lastDay = DateTime(current.year, targetMonth + 1, 0).day;
      return DateTime(
        current.year,
        targetMonth,
        dayOfMonth > lastDay ? lastDay : dayOfMonth,
        current.hour,
        current.minute,
        current.second,
      );
    }
    if (frequency == 'yearly') {
      final lastDay = DateTime(current.year + 1, current.month + 1, 0).day;
      return DateTime(
        current.year + 1,
        current.month,
        dayOfMonth > lastDay ? lastDay : dayOfMonth,
        current.hour,
        current.minute,
        current.second,
      );
    }
    throw StateError('Unsupported recurring expense frequency.');
  }

  Future<int> getCostOfGoodsSold({DateTime? from, DateTime? to}) async {
    final query = select(inventoryMovements)
      ..where(
        (t) =>
            t.movementType.equals('sale') &
            t.costOfGoodsSoldMinorUnits.isNotNull(),
      );
    if (from != null) {
      query.where((t) => t.occurredAt.isBiggerOrEqualValue(from));
    }
    if (to != null) query.where((t) => t.occurredAt.isSmallerThanValue(to));
    final rows = await query.get();
    return rows.fold<int>(
      0,
      (sum, row) => sum + (row.costOfGoodsSoldMinorUnits ?? 0),
    );
  }

  Future<int> addExpense(ExpensesCompanion expense) {
    if (expense.title.value.trim().isEmpty ||
        expense.amountMinorUnits.value <= 0) {
      throw StateError('Expense title and positive amount are required.');
    }
    return into(expenses).insert(expense);
  }

  Future<List<Expense>> getExpenses({DateTime? from, DateTime? to}) {
    final query = select(expenses);
    if (from != null) query.where((t) => t.spentAt.isBiggerOrEqualValue(from));
    if (to != null) query.where((t) => t.spentAt.isSmallerThanValue(to));
    query.orderBy([(t) => OrderingTerm.desc(t.spentAt)]);
    return query.get();
  }

  Future<int> addIncome(IncomeEntriesCompanion income) {
    const types = {'membership', 'personal_training', 'product_sale', 'other'};
    if (income.title.value.trim().isEmpty ||
        income.amountMinorUnits.value <= 0 ||
        (income.incomeType.present &&
            !types.contains(income.incomeType.value))) {
      throw StateError('Income title, type and positive amount are required.');
    }
    return into(incomeEntries).insert(income);
  }

  Future<List<IncomeEntry>> getIncome({DateTime? from, DateTime? to}) {
    final query = select(incomeEntries);
    if (from != null) {
      query.where((t) => t.receivedAt.isBiggerOrEqualValue(from));
    }
    if (to != null) query.where((t) => t.receivedAt.isSmallerThanValue(to));
    query.orderBy([(t) => OrderingTerm.desc(t.receivedAt)]);
    return query.get();
  }

  Future<List<InventoryItem>> getInventoryItems({bool activeOnly = true}) {
    final query = select(inventoryItems);
    if (activeOnly) query.where((t) => t.isActive.equals(true));
    query.orderBy([(t) => OrderingTerm.asc(t.name)]);
    return query.get();
  }

  Future<int> addInventoryItem(InventoryItemsCompanion item) {
    if (item.name.value.trim().isEmpty ||
        (item.quantity.present && item.quantity.value < 0) ||
        (item.reorderLevel.present && item.reorderLevel.value < 0) ||
        (item.costPerUnitMinorUnits.present &&
            item.costPerUnitMinorUnits.value < 0) ||
        (item.sellingPriceMinorUnits.present &&
            item.sellingPriceMinorUnits.value < 0)) {
      throw StateError('Inventory item details and quantities must be valid.');
    }
    return into(inventoryItems).insert(item);
  }

  Future<void> adjustStock({
    required int itemId,
    required int quantityChange,
    required String movementType,
    String? notes,
    int? purchaseCostTotalMinorUnits,
  }) async {
    const types = {'purchase', 'sale', 'adjustment', 'damaged'};
    final invalidDirection =
        (movementType == 'purchase' && quantityChange < 0) ||
        ((movementType == 'sale' || movementType == 'damaged') &&
            quantityChange > 0);
    if (quantityChange == 0 ||
        !types.contains(movementType) ||
        invalidDirection ||
        (movementType == 'purchase' &&
            purchaseCostTotalMinorUnits != null &&
            purchaseCostTotalMinorUnits <= 0)) {
      throw StateError(
        'A non-zero stock change and valid movement type are required.',
      );
    }
    await transaction(() async {
      final item = await (select(
        inventoryItems,
      )..where((t) => t.id.equals(itemId))).getSingleOrNull();
      if (item == null) throw StateError('Inventory item was not found.');
      final nextQuantity = item.quantity + quantityChange;
      if (nextQuantity < 0) throw StateError('Stock cannot become negative.');
      var nextCost = item.costPerUnitMinorUnits;
      int? cogs;
      if (movementType == 'purchase' && purchaseCostTotalMinorUnits != null) {
        nextCost =
            (item.quantity * item.costPerUnitMinorUnits +
                purchaseCostTotalMinorUnits) ~/
            nextQuantity;
      } else if (movementType == 'sale') {
        cogs = (-quantityChange) * item.costPerUnitMinorUnits;
      }
      await (update(inventoryItems)..where((t) => t.id.equals(itemId))).write(
        InventoryItemsCompanion(
          quantity: Value(nextQuantity),
          costPerUnitMinorUnits: Value(nextCost),
          updatedAt: Value(DateTime.now()),
        ),
      );
      await into(inventoryMovements).insert(
        InventoryMovementsCompanion.insert(
          itemId: itemId,
          quantityChange: quantityChange,
          movementType: movementType,
          costOfGoodsSoldMinorUnits: Value.absentIfNull(cogs),
          purchaseCostTotalMinorUnits: Value.absentIfNull(
            movementType == 'purchase' ? purchaseCostTotalMinorUnits : null,
          ),
          notes: notes == null || notes.trim().isEmpty
              ? const Value.absent()
              : Value(notes.trim()),
        ),
      );
    });
  }

  Future<List<InventoryMovement>> getInventoryMovements(int itemId) =>
      (select(inventoryMovements)
            ..where((t) => t.itemId.equals(itemId))
            ..orderBy([(t) => OrderingTerm.desc(t.occurredAt)]))
          .get();
}
