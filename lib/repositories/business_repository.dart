import '../database/app_database.dart';
import '../database/daos/business_dao.dart';

class BusinessSummary {
  const BusinessSummary({
    required this.incomeMinorUnits,
    required this.expenseMinorUnits,
    required this.netMinorUnits,
  });

  final int incomeMinorUnits;
  final int expenseMinorUnits;
  final int netMinorUnits;
}

class BusinessRepository {
  BusinessRepository(AppDatabase database) : _dao = database.businessDao;

  final BusinessDao _dao;

  Future<List<ExpenseCategory>> getExpenseCategories() =>
      _dao.getExpenseCategories();
  Future<int> addExpenseCategory(String name) =>
      _dao.addExpenseCategory(name);
  Future<int> addExpense(ExpensesCompanion expense) => _dao.addExpense(expense);
  Future<List<Expense>> getExpenses({DateTime? from, DateTime? to}) =>
      _dao.getExpenses(from: from, to: to);
  Future<int> addIncome(IncomeEntriesCompanion income) => _dao.addIncome(income);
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
  }) => _dao.adjustStock(
        itemId: itemId,
        quantityChange: quantityChange,
        movementType: movementType,
        notes: notes,
      );
  Future<List<InventoryMovement>> getInventoryMovements(int itemId) =>
      _dao.getInventoryMovements(itemId);

  Future<BusinessSummary> getSummary({DateTime? from, DateTime? to}) async {
    final income = await getIncome(from: from, to: to);
    final expenses = await getExpenses(from: from, to: to);
    final incomeTotal = income.fold<int>(0, (sum, row) => sum + row.amountMinorUnits);
    final expenseTotal = expenses.fold<int>(0, (sum, row) => sum + row.amountMinorUnits);
    return BusinessSummary(
      incomeMinorUnits: incomeTotal,
      expenseMinorUnits: expenseTotal,
      netMinorUnits: incomeTotal - expenseTotal,
    );
  }
}
