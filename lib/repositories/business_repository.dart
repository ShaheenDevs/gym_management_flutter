import '../database/app_database.dart';
import '../database/daos/business_dao.dart';
import '../database/daos/payment_dao.dart';

class BusinessSummary {
  const BusinessSummary({
    required this.otherIncomeMinorUnits,
    required this.membershipCollectionsMinorUnits,
    required this.refundsMinorUnits,
    required this.expenseMinorUnits,
    required this.costOfGoodsSoldMinorUnits,
  });

  final int otherIncomeMinorUnits;
  final int membershipCollectionsMinorUnits;
  final int refundsMinorUnits;
  final int expenseMinorUnits;
  final int costOfGoodsSoldMinorUnits;

  int get grossProfitMinorUnits => incomeMinorUnits - costOfGoodsSoldMinorUnits;
  int get incomeMinorUnits =>
      otherIncomeMinorUnits +
      membershipCollectionsMinorUnits -
      refundsMinorUnits;
  int get netMinorUnits =>
      incomeMinorUnits - expenseMinorUnits - costOfGoodsSoldMinorUnits;
}

class ExpenseCategoryTotal {
  const ExpenseCategoryTotal({
    required this.categoryName,
    required this.amountMinorUnits,
  });

  final String categoryName;
  final int amountMinorUnits;
}

class InventoryValuation {
  const InventoryValuation({
    required this.itemCount,
    required this.totalUnits,
    required this.costValueMinorUnits,
    required this.retailValueMinorUnits,
  });

  final int itemCount;
  final int totalUnits;
  final int costValueMinorUnits;
  final int retailValueMinorUnits;

  int get potentialMarginMinorUnits =>
      retailValueMinorUnits - costValueMinorUnits;
}

class BusinessRepository {
  BusinessRepository(AppDatabase database)
    : _dao = database.businessDao,
      _paymentDao = database.paymentDao;

  final BusinessDao _dao;
  final PaymentDao _paymentDao;

  Future<List<ExpenseCategory>> getExpenseCategories() =>
      _dao.getExpenseCategories();
  Future<int> addExpenseCategory(String name) => _dao.addExpenseCategory(name);
  Future<List<RecurringExpenseTemplate>> getRecurringExpenseTemplates() =>
      _dao.getRecurringExpenseTemplates();
  Future<int> addRecurringExpenseTemplate(
    RecurringExpenseTemplatesCompanion template,
  ) => _dao.addRecurringExpenseTemplate(template);
  Future<int> processDueRecurringExpenses({DateTime? through}) =>
      _dao.processDueRecurringExpenses(through: through);
  Future<void> setRecurringExpenseActive(int id, bool active) =>
      _dao.setRecurringExpenseActive(id, active);
  Future<int> addExpense(ExpensesCompanion expense) => _dao.addExpense(expense);
  Future<List<Expense>> getExpenses({DateTime? from, DateTime? to}) =>
      _dao.getExpenses(from: from, to: to);
  Future<int> addIncome(IncomeEntriesCompanion income) =>
      _dao.addIncome(income);
  Future<List<IncomeEntry>> getIncome({DateTime? from, DateTime? to}) =>
      _dao.getIncome(from: from, to: to);
  Future<List<InventoryItem>> getInventoryItems({bool activeOnly = true}) =>
      _dao.getInventoryItems(activeOnly: activeOnly);
  Future<int> addInventoryItem(InventoryItemsCompanion item) =>
      _dao.addInventoryItem(item);
  Future<void> adjustStock({
    required int itemId,
    required int quantityChange,
    required String movementType,
    String? notes,
    int? purchaseCostTotalMinorUnits,
  }) => _dao.adjustStock(
    itemId: itemId,
    quantityChange: quantityChange,
    movementType: movementType,
    notes: notes,
    purchaseCostTotalMinorUnits: purchaseCostTotalMinorUnits,
  );
  Future<List<InventoryMovement>> getInventoryMovements(int itemId) =>
      _dao.getInventoryMovements(itemId);
  Future<int> getCostOfGoodsSold({DateTime? from, DateTime? to}) =>
      _dao.getCostOfGoodsSold(from: from, to: to);

  bool _inRange(DateTime value, DateTime? from, DateTime? to) =>
      (from == null || !value.isBefore(from)) &&
      (to == null || value.isBefore(to));

  Future<BusinessSummary> getSummary({DateTime? from, DateTime? to}) async {
    final results = await Future.wait([
      getIncome(from: from, to: to),
      getExpenses(from: from, to: to),
      _paymentDao.getAllPayments(),
      _paymentDao.getAllRefunds(),
      _dao.getCostOfGoodsSold(from: from, to: to),
    ]);
    final income = results[0] as List<IncomeEntry>;
    final expenses = results[1] as List<Expense>;
    final payments = results[2] as List<Payment>;
    final refunds = results[3] as List<Refund>;
    final cogs = results[4] as int;
    final otherIncome = income
        .where((row) => row.incomeType != 'membership')
        .fold<int>(0, (sum, row) => sum + row.amountMinorUnits);
    final expenseTotal = expenses.fold<int>(
      0,
      (sum, row) => sum + row.amountMinorUnits,
    );
    final membershipCollections = payments
        .where(
          (row) => row.status == 'completed' && _inRange(row.paidAt, from, to),
        )
        .fold<int>(0, (sum, row) => sum + row.amountMinorUnits);
    final refundTotal = refunds
        .where((row) => _inRange(row.processedAt, from, to))
        .fold<int>(0, (sum, row) => sum + row.amountMinorUnits);
    return BusinessSummary(
      otherIncomeMinorUnits: otherIncome,
      membershipCollectionsMinorUnits: membershipCollections,
      refundsMinorUnits: refundTotal,
      expenseMinorUnits: expenseTotal,
      costOfGoodsSoldMinorUnits: cogs,
    );
  }

  Future<List<ExpenseCategoryTotal>> getExpenseBreakdown({
    DateTime? from,
    DateTime? to,
  }) async {
    final results = await Future.wait([
      getExpenses(from: from, to: to),
      getExpenseCategories(),
    ]);
    final expenses = results[0] as List<Expense>;
    final categories = results[1] as List<ExpenseCategory>;
    final names = {
      for (final category in categories) category.id: category.name,
    };
    final totals = <String, int>{};
    for (final expense in expenses) {
      final name = names[expense.categoryId] ?? 'Uncategorised';
      totals.update(
        name,
        (value) => value + expense.amountMinorUnits,
        ifAbsent: () => expense.amountMinorUnits,
      );
    }
    final rows =
        totals.entries
            .map(
              (entry) => ExpenseCategoryTotal(
                categoryName: entry.key,
                amountMinorUnits: entry.value,
              ),
            )
            .toList()
          ..sort((a, b) => b.amountMinorUnits.compareTo(a.amountMinorUnits));
    return rows;
  }

  Future<InventoryValuation> getInventoryValuation() async {
    final items = await getInventoryItems(activeOnly: false);
    var units = 0;
    var cost = 0;
    var retail = 0;
    for (final item in items) {
      units += item.quantity;
      cost += item.quantity * item.costPerUnitMinorUnits;
      retail += item.quantity * item.sellingPriceMinorUnits;
    }
    return InventoryValuation(
      itemCount: items.length,
      totalUnits: units,
      costValueMinorUnits: cost,
      retailValueMinorUnits: retail,
    );
  }
}
