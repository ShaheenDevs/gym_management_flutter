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

  test(
    'processes recurring expenses once and preserves month-end schedule dates',
    () async {
      final categoryId = await repository.addExpenseCategory('Rent');
      await repository.addRecurringExpenseTemplate(
        RecurringExpenseTemplatesCompanion.insert(
          title: 'Monthly rent',
          amountMinorUnits: 500000,
          categoryId: Value(categoryId),
          frequency: 'monthly',
          nextDueAt: DateTime(2026, 1, 31),
          dayOfMonth: const Value(31),
        ),
      );

      final generated = await repository.processDueRecurringExpenses(
        through: DateTime(2026, 3, 31, 23, 59),
      );
      expect(generated, 3);
      final rows = await repository.getExpenses(
        from: DateTime(2026, 1, 1),
        to: DateTime(2026, 4, 1),
      );
      expect(rows.map((row) => row.spentAt.day).toList(), [31, 28, 31]);
      expect(
        await repository.processDueRecurringExpenses(
          through: DateTime(2026, 3, 31, 23, 59),
        ),
        0,
      );
      final template = (await repository.getRecurringExpenseTemplates()).single;
      expect(template.nextDueAt, DateTime(2026, 4, 30));
    },
  );

  test(
    'updates weighted average purchase cost and records sale COGS',
    () async {
      final itemId = await repository.addInventoryItem(
        InventoryItemsCompanion.insert(
          name: 'Retail protein',
          quantity: const Value(10),
          costPerUnitMinorUnits: const Value(20000),
          sellingPriceMinorUnits: const Value(40000),
        ),
      );
      await repository.adjustStock(
        itemId: itemId,
        quantityChange: 5,
        movementType: 'purchase',
        purchaseCostTotalMinorUnits: 150000,
      );
      await repository.adjustStock(
        itemId: itemId,
        quantityChange: -4,
        movementType: 'sale',
      );
      final item = (await repository.getInventoryItems()).single;
      expect(item.quantity, 11);
      expect(item.costPerUnitMinorUnits, 23333);
      final movements = await repository.getInventoryMovements(itemId);
      expect(
        movements
            .singleWhere((row) => row.movementType == 'purchase')
            .purchaseCostTotalMinorUnits,
        150000,
      );
      expect(
        movements
            .singleWhere((row) => row.movementType == 'sale')
            .costOfGoodsSoldMinorUnits,
        93332,
      );
      expect(
        await repository.getCostOfGoodsSold(
          from: DateTime(2000),
          to: DateTime(2100),
        ),
        93332,
      );
      final summary = await repository.getSummary(
        from: DateTime(2000),
        to: DateTime(2100),
      );
      expect(summary.costOfGoodsSoldMinorUnits, 93332);
      expect(summary.netMinorUnits, -93332);
    },
  );

  test(
    'records expenses and income and calculates net operating result',
    () async {
      final categoryId = await repository.addExpenseCategory('Utilities');
      await repository.addExpense(
        ExpensesCompanion.insert(
          categoryId: Value(categoryId),
          title: 'Electricity bill',
          amountMinorUnits: 125000,
          spentAt: Value(DateTime(2026, 12, 2)),
        ),
      );
      await repository.addIncome(
        IncomeEntriesCompanion.insert(
          title: 'Personal training',
          incomeType: const Value('personal_training'),
          amountMinorUnits: 300000,
          receivedAt: Value(DateTime(2026, 12, 3)),
        ),
      );

      final summary = await repository.getSummary(
        from: DateTime(2026, 12, 1),
        to: DateTime(2026, 12, 31, 23, 59, 59),
      );
      expect(summary.incomeMinorUnits, 300000);
      expect(summary.expenseMinorUnits, 125000);
      expect(summary.netMinorUnits, 175000);
    },
  );

  test(
    'monthly date range includes the selected month and excludes next month',
    () async {
      await repository.addExpense(
        ExpensesCompanion.insert(
          title: 'Last day expense',
          amountMinorUnits: 10000,
          spentAt: Value(DateTime(2026, 12, 31, 23, 59, 59)),
        ),
      );
      await repository.addExpense(
        ExpensesCompanion.insert(
          title: 'Next month expense',
          amountMinorUnits: 20000,
          spentAt: Value(DateTime(2027, 1, 1)),
        ),
      );
      await repository.addIncome(
        IncomeEntriesCompanion.insert(
          title: 'December income',
          amountMinorUnits: 50000,
          receivedAt: Value(DateTime(2026, 12, 31, 23, 59, 59)),
        ),
      );
      await repository.addIncome(
        IncomeEntriesCompanion.insert(
          title: 'January income',
          amountMinorUnits: 90000,
          receivedAt: Value(DateTime(2027, 1, 1)),
        ),
      );

      final summary = await repository.getSummary(
        from: DateTime(2026, 12, 1),
        to: DateTime(2027, 1, 1),
      );
      expect(summary.incomeMinorUnits, 50000);
      expect(summary.expenseMinorUnits, 10000);
      expect(summary.netMinorUnits, 40000);
    },
  );

  test(
    'cash report includes membership collections and refunds exactly once',
    () async {
      final memberId = await database
          .into(database.members)
          .insert(
            MembersCompanion.insert(
              memberCode: 'M-REPORT-01',
              fullName: 'Report Member',
              phone: '03000000001',
              registrationDate: DateTime(2026, 12, 1),
            ),
          );
      final planId = await database
          .into(database.membershipPlans)
          .insert(
            MembershipPlansCompanion.insert(
              name: 'Monthly',
              durationDays: 30,
              priceMinorUnits: 100000,
            ),
          );
      final subscriptionId = await database
          .into(database.subscriptions)
          .insert(
            SubscriptionsCompanion.insert(
              memberId: memberId,
              planId: planId,
              startDate: DateTime(2026, 12, 1),
              endDate: DateTime(2026, 12, 31),
              priceMinorUnits: 100000,
            ),
          );
      final invoiceId = await database
          .into(database.invoices)
          .insert(
            InvoicesCompanion.insert(
              invoiceNumber: 'INV-REPORT-01',
              memberId: memberId,
              subscriptionId: subscriptionId,
              amountMinorUnits: 100000,
              issuedAt: Value(DateTime(2026, 12, 1)),
            ),
          );
      final paymentId = await database
          .into(database.payments)
          .insert(
            PaymentsCompanion.insert(
              memberId: memberId,
              invoiceId: Value(invoiceId),
              subscriptionId: Value(subscriptionId),
              amountMinorUnits: 50000,
              paidAt: Value(DateTime(2026, 12, 15)),
            ),
          );
      await database
          .into(database.refunds)
          .insert(
            RefundsCompanion.insert(
              paymentId: paymentId,
              amountMinorUnits: 5000,
              reason: 'Partial refund',
              processedAt: Value(DateTime(2026, 12, 20)),
            ),
          );
      await repository.addIncome(
        IncomeEntriesCompanion.insert(
          title: 'PT session',
          incomeType: const Value('personal_training'),
          amountMinorUnits: 10000,
          receivedAt: Value(DateTime(2026, 12, 10)),
        ),
      );
      await repository.addIncome(
        IncomeEntriesCompanion.insert(
          title: 'Legacy manual membership',
          incomeType: const Value('membership'),
          amountMinorUnits: 25000,
          receivedAt: Value(DateTime(2026, 12, 12)),
        ),
      );

      final summary = await repository.getSummary(
        from: DateTime(2026, 12, 1),
        to: DateTime(2027, 1, 1),
      );
      expect(summary.membershipCollectionsMinorUnits, 50000);
      expect(summary.refundsMinorUnits, 5000);
      expect(summary.otherIncomeMinorUnits, 10000);
      expect(summary.incomeMinorUnits, 55000);
    },
  );

  test('groups expenses by category in descending amount order', () async {
    final rentId = await repository.addExpenseCategory('Rent');
    final utilitiesId = await repository.addExpenseCategory('Utilities');
    await repository.addExpense(
      ExpensesCompanion.insert(
        title: 'Electricity',
        categoryId: Value(utilitiesId),
        amountMinorUnits: 15000,
        spentAt: Value(DateTime(2026, 12, 5)),
      ),
    );
    await repository.addExpense(
      ExpensesCompanion.insert(
        title: 'Gym rent',
        categoryId: Value(rentId),
        amountMinorUnits: 45000,
        spentAt: Value(DateTime(2026, 12, 6)),
      ),
    );
    await repository.addExpense(
      ExpensesCompanion.insert(
        title: 'Misc',
        amountMinorUnits: 5000,
        spentAt: Value(DateTime(2026, 12, 7)),
      ),
    );

    final breakdown = await repository.getExpenseBreakdown(
      from: DateTime(2026, 12, 1),
      to: DateTime(2027, 1, 1),
    );
    expect(breakdown.map((row) => row.categoryName).toList(), [
      'Rent',
      'Utilities',
      'Uncategorised',
    ]);
    expect(breakdown.map((row) => row.amountMinorUnits).toList(), [
      45000,
      15000,
      5000,
    ]);
  });

  test('values current stock at cost and retail prices', () async {
    await repository.addInventoryItem(
      InventoryItemsCompanion.insert(
        name: 'Bottle',
        quantity: const Value(4),
        costPerUnitMinorUnits: const Value(10000),
        sellingPriceMinorUnits: const Value(15000),
      ),
    );
    await repository.addInventoryItem(
      InventoryItemsCompanion.insert(
        name: 'Towel',
        quantity: const Value(3),
        costPerUnitMinorUnits: const Value(5000),
        sellingPriceMinorUnits: const Value(8000),
      ),
    );

    final valuation = await repository.getInventoryValuation();
    expect(valuation.itemCount, 2);
    expect(valuation.totalUnits, 7);
    expect(valuation.costValueMinorUnits, 55000);
    expect(valuation.retailValueMinorUnits, 84000);
    expect(valuation.potentialMarginMinorUnits, 29000);
  });

  test('rejects zero or negative expense and income amounts', () {
    expect(
      () => repository.addExpense(
        ExpensesCompanion.insert(title: 'Invalid expense', amountMinorUnits: 0),
      ),
      throwsA(isA<StateError>()),
    );
    expect(
      () => repository.addIncome(
        IncomeEntriesCompanion.insert(
          title: 'Invalid income',
          amountMinorUnits: -100,
        ),
      ),
      throwsA(isA<StateError>()),
    );
  });

  test(
    'tracks inventory stock movements and prevents negative stock',
    () async {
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
    },
  );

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
