import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_management_flutter/database/app_database.dart';
import 'package:gym_management_flutter/repositories/business_repository.dart';

void main() {
  late AppDatabase database;
  late BusinessRepository repository;

  setUp(() {
    database = AppDatabase.forTesting(NativeDatabase.memory());
    repository = BusinessRepository(database);
  });

  tearDown(() async => database.close());

  test('records expenses and income and calculates net operating result', () async {
    final categoryId = await repository.addExpenseCategory('Utilities');
    await repository.addExpense(ExpensesCompanion.insert(
      categoryId: Value(categoryId),
      title: 'Electricity bill',
      amountMinorUnits: 125000,
      spentAt: Value(DateTime(2026, 12, 2)),
    ));
    await repository.addIncome(IncomeEntriesCompanion.insert(
      title: 'Personal training',
      incomeType: const Value('personal_training'),
      amountMinorUnits: 300000,
      receivedAt: Value(DateTime(2026, 12, 3)),
    ));

    final summary = await repository.getSummary(
      from: DateTime(2026, 12, 1),
      to: DateTime(2026, 12, 31, 23, 59, 59),
    );
    expect(summary.incomeMinorUnits, 300000);
    expect(summary.expenseMinorUnits, 125000);
    expect(summary.netMinorUnits, 175000);
  });

  test('monthly date range includes the selected month and excludes next month', () async {
    await repository.addExpense(ExpensesCompanion.insert(
      title: 'Last day expense',
      amountMinorUnits: 10000,
      spentAt: Value(DateTime(2026, 12, 31, 23, 59, 59)),
    ));
    await repository.addExpense(ExpensesCompanion.insert(
      title: 'Next month expense',
      amountMinorUnits: 20000,
      spentAt: Value(DateTime(2027, 1, 1)),
    ));
    await repository.addIncome(IncomeEntriesCompanion.insert(
      title: 'December income',
      amountMinorUnits: 50000,
      receivedAt: Value(DateTime(2026, 12, 31, 23, 59, 59)),
    ));
    await repository.addIncome(IncomeEntriesCompanion.insert(
      title: 'January income',
      amountMinorUnits: 90000,
      receivedAt: Value(DateTime(2027, 1, 1)),
    ));

    final summary = await repository.getSummary(
      from: DateTime(2026, 12, 1),
      to: DateTime(2027, 1, 1),
    );
    expect(summary.incomeMinorUnits, 50000);
    expect(summary.expenseMinorUnits, 10000);
    expect(summary.netMinorUnits, 40000);
  });

  test('rejects zero or negative expense and income amounts', () {
    expect(
      () => repository.addExpense(ExpensesCompanion.insert(
        title: 'Invalid expense',
        amountMinorUnits: 0,
      )),
      throwsA(isA<StateError>()),
    );
    expect(
      () => repository.addIncome(IncomeEntriesCompanion.insert(
        title: 'Invalid income',
        amountMinorUnits: -100,
      )),
      throwsA(isA<StateError>()),
    );
  });

  test('tracks inventory stock movements and prevents negative stock', () async {
    final itemId = await repository.addInventoryItem(
      InventoryItemsCompanion.insert(
        name: 'Protein shaker',
        quantity: const Value(10),
        reorderLevel: const Value(2),
        costPerUnitMinorUnits: const Value(25000),
        sellingPriceMinorUnits: const Value(40000),
      ),
    );
    await repository.adjustStock(
      itemId: itemId,
      quantityChange: -3,
      movementType: 'sale',
      notes: 'Counter sale',
    );
    final items = await repository.getInventoryItems();
    expect(items.single.quantity, 7);
    final movements = await repository.getInventoryMovements(itemId);
    expect(movements.single.quantityChange, -3);

    await expectLater(
      repository.adjustStock(
        itemId: itemId,
        quantityChange: -8,
        movementType: 'sale',
      ),
      throwsA(isA<StateError>()),
    );
    expect((await repository.getInventoryItems()).single.quantity, 7);
  });

  test('rejects invalid inventory item data', () {
    expect(
      () => repository.addInventoryItem(
        InventoryItemsCompanion.insert(
          name: 'Invalid item',
          quantity: const Value(-1),
        ),
      ),
      throwsA(isA<StateError>()),
    );
  });
}
