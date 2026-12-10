import 'package:drift/drift.dart';

import '../app_database.dart';

part 'business_dao.g.dart';

@DriftAccessor(tables: [
  ExpenseCategories,
  Expenses,
  IncomeEntries,
  InventoryItems,
  InventoryMovements,
])
class BusinessDao extends DatabaseAccessor<AppDatabase>
    with _$BusinessDaoMixin {
  BusinessDao(super.db);

  Future<List<ExpenseCategory>> getExpenseCategories() =>
      (select(expenseCategories)..orderBy([(t) => OrderingTerm.asc(t.name)])).get();

  Future<int> addExpenseCategory(String name) {
    if (name.trim().isEmpty) throw StateError('Category name is required.');
    return into(expenseCategories).insert(
      ExpenseCategoriesCompanion.insert(name: name.trim()),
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
        (income.incomeType.present && !types.contains(income.incomeType.value))) {
      throw StateError('Income title, type and positive amount are required.');
    }
    return into(incomeEntries).insert(income);
  }

  Future<List<IncomeEntry>> getIncome({DateTime? from, DateTime? to}) {
    final query = select(incomeEntries);
    if (from != null) query.where((t) => t.receivedAt.isBiggerOrEqualValue(from));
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
        (item.costPerUnitMinorUnits.present && item.costPerUnitMinorUnits.value < 0) ||
        (item.sellingPriceMinorUnits.present && item.sellingPriceMinorUnits.value < 0)) {
      throw StateError('Inventory item details and quantities must be valid.');
    }
    return into(inventoryItems).insert(item);
  }

  Future<void> adjustStock({
    required int itemId,
    required int quantityChange,
    required String movementType,
    String? notes,
  }) async {
    const types = {'purchase', 'sale', 'adjustment', 'damaged'};
    if (quantityChange == 0 || !types.contains(movementType)) {
      throw StateError('A non-zero stock change and valid movement type are required.');
    }
    await transaction(() async {
      final item = await (select(inventoryItems)
            ..where((t) => t.id.equals(itemId)))
          .getSingleOrNull();
      if (item == null) throw StateError('Inventory item was not found.');
      final nextQuantity = item.quantity + quantityChange;
      if (nextQuantity < 0) throw StateError('Stock cannot become negative.');
      await (update(inventoryItems)..where((t) => t.id.equals(itemId))).write(
        InventoryItemsCompanion(
          quantity: Value(nextQuantity),
          updatedAt: Value(DateTime.now()),
        ),
      );
      await into(inventoryMovements).insert(InventoryMovementsCompanion.insert(
        itemId: itemId,
        quantityChange: quantityChange,
        movementType: movementType,
        notes: notes == null || notes.trim().isEmpty
            ? const Value.absent()
            : Value(notes.trim()),
      ));
    });
  }

  Future<List<InventoryMovement>> getInventoryMovements(int itemId) =>
      (select(inventoryMovements)
            ..where((t) => t.itemId.equals(itemId))
            ..orderBy([(t) => OrderingTerm.desc(t.occurredAt)]))
          .get();
}
