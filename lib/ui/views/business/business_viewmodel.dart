import 'package:drift/drift.dart';
import 'package:gym_management_flutter/app/app.locator.dart';
import 'package:gym_management_flutter/auth/auth_session_service.dart';
import 'package:gym_management_flutter/auth/role_permissions.dart';
import 'package:gym_management_flutter/database/app_database.dart';
import 'package:gym_management_flutter/repositories/business_repository.dart';
import 'package:gym_management_flutter/repositories/dashboard_shortcut_repository.dart';
import 'package:stacked/stacked.dart';

class BusinessViewModel extends BaseViewModel {
  BusinessViewModel()
    : _database = locator<AppDatabase>(),
      _session = locator<AuthSessionService>(),
      _shortcutPreferences = DashboardShortcutRepository(
        locator<AppDatabase>(),
      ) {
    _repository = BusinessRepository(_database);
  }

  final AppDatabase _database;
  final AuthSessionService _session;
  final DashboardShortcutRepository _shortcutPreferences;
  late final BusinessRepository _repository;

  List<ExpenseCategory> categories = [];
  List<RecurringExpenseTemplate> recurringTemplates = [];
  List<Expense> expenses = [];
  List<IncomeEntry> incomeEntries = [];
  List<InventoryItem> inventoryItems = [];
  BusinessSummary? summary;
  List<ExpenseCategoryTotal> expenseBreakdown = [];
  InventoryValuation? inventoryValuation;
  String? errorMessage;
  String? successMessage;
  String? tabPreferenceErrorMessage;
  bool showTabIcons = true;
  DateTime selectedMonth = DateTime(DateTime.now().year, DateTime.now().month);

  String get monthLabel =>
      '${_monthNames[selectedMonth.month - 1]} ${selectedMonth.year}';
  DateTime get defaultEntryDate {
    final now = DateTime.now();
    final lastDay = DateTime(
      selectedMonth.year,
      selectedMonth.month + 1,
      0,
    ).day;
    final day = now.day > lastDay ? lastDay : now.day;
    return DateTime(selectedMonth.year, selectedMonth.month, day);
  }

  bool get canAdvanceMonth {
    final now = DateTime.now();
    return selectedMonth.year < now.year ||
        (selectedMonth.year == now.year && selectedMonth.month < now.month);
  }

  static const _monthNames = [
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ];

  Future<void> changeMonth(int offset) async {
    final next = DateTime(selectedMonth.year, selectedMonth.month + offset);
    final now = DateTime.now();
    final current = DateTime(now.year, now.month);
    if (next.isAfter(current) || next.year < 2000) return;
    selectedMonth = next;
    await initialise();
  }

  bool get canManageFinance =>
      _session.can(AppPermission.manageBusinessFinance);
  bool get canManageInventory => _session.can(AppPermission.manageInventory);

  Future<void> initialise() async {
    if (!canManageFinance && !canManageInventory) {
      errorMessage = 'You do not have permission to manage business records.';
      notifyListeners();
      return;
    }
    setBusy(true);
    errorMessage = null;
    tabPreferenceErrorMessage = null;
    try {
      try {
        showTabIcons = await _shortcutPreferences.getTabIconsVisible();
      } catch (_) {
        tabPreferenceErrorMessage =
            'Tab display preference could not be loaded.';
      }
      final from = selectedMonth;
      final to = DateTime(selectedMonth.year, selectedMonth.month + 1);
      if (canManageFinance) {
        await _repository.processDueRecurringExpenses();
        final results = await Future.wait([
          _repository.getExpenseCategories(),
          _repository.getExpenses(from: from, to: to),
          _repository.getIncome(from: from, to: to),
          _repository.getSummary(from: from, to: to),
          _repository.getExpenseBreakdown(from: from, to: to),
          _repository.getRecurringExpenseTemplates(),
        ]);
        categories = results[0] as List<ExpenseCategory>;
        expenses = results[1] as List<Expense>;
        incomeEntries = results[2] as List<IncomeEntry>;
        summary = results[3] as BusinessSummary;
        expenseBreakdown = results[4] as List<ExpenseCategoryTotal>;
        recurringTemplates = results[5] as List<RecurringExpenseTemplate>;
      } else {
        categories = [];
        expenses = [];
        incomeEntries = [];
        summary = null;
        expenseBreakdown = [];
        recurringTemplates = [];
      }
      if (canManageInventory) {
        final results = await Future.wait([
          _repository.getInventoryItems(activeOnly: false),
          _repository.getInventoryValuation(),
        ]);
        inventoryItems = results[0] as List<InventoryItem>;
        inventoryValuation = results[1] as InventoryValuation;
      } else {
        inventoryItems = [];
        inventoryValuation = null;
      }
    } catch (_) {
      errorMessage = 'Business records could not be loaded. Please retry.';
    } finally {
      setBusy(false);
    }
  }

  Future<void> addCategory(String name) async {
    _requireFinancePermission();
    await _repository.addExpenseCategory(name);
    successMessage = 'Expense category created.';
    await initialise();
  }

  Future<void> addRecurringExpense({
    required String title,
    required int amountMinorUnits,
    required String frequency,
    required DateTime nextDueAt,
    int? categoryId,
    required String paymentMethod,
    String? vendor,
    String? notes,
  }) async {
    _requireFinancePermission();
    await _repository.addRecurringExpenseTemplate(
      RecurringExpenseTemplatesCompanion.insert(
        title: title.trim(),
        amountMinorUnits: amountMinorUnits,
        frequency: frequency,
        nextDueAt: nextDueAt,
        dayOfMonth: Value(nextDueAt.day),
        categoryId: Value.absentIfNull(categoryId),
        paymentMethod: Value(paymentMethod),
        vendor: Value.absentIfNull(
          vendor?.trim().isEmpty == true ? null : vendor?.trim(),
        ),
        notes: Value.absentIfNull(
          notes?.trim().isEmpty == true ? null : notes?.trim(),
        ),
      ),
    );
    successMessage = 'Recurring expense schedule created.';
    await initialise();
  }

  Future<void> setRecurringExpenseActive(int id, bool active) async {
    _requireFinancePermission();
    await _repository.setRecurringExpenseActive(id, active);
    await initialise();
  }

  Future<void> addExpense({
    required String title,
    required int amountMinorUnits,
    int? categoryId,
    required String paymentMethod,
    String? vendor,
    String? notes,
    DateTime? spentAt,
  }) async {
    _requireFinancePermission();
    await _repository.addExpense(
      ExpensesCompanion.insert(
        title: title.trim(),
        amountMinorUnits: amountMinorUnits,
        categoryId: categoryId == null
            ? const Value.absent()
            : Value(categoryId),
        paymentMethod: Value(paymentMethod),
        vendor: vendor == null || vendor.trim().isEmpty
            ? const Value.absent()
            : Value(vendor.trim()),
        notes: notes == null || notes.trim().isEmpty
            ? const Value.absent()
            : Value(notes.trim()),
        spentAt: spentAt == null ? const Value.absent() : Value(spentAt),
      ),
    );
    successMessage = 'Expense saved.';
    await initialise();
  }

  Future<void> addIncome({
    required String title,
    required String incomeType,
    required int amountMinorUnits,
    required String paymentMethod,
    String? reference,
    String? notes,
    DateTime? receivedAt,
  }) async {
    _requireFinancePermission();
    await _repository.addIncome(
      IncomeEntriesCompanion.insert(
        title: title.trim(),
        incomeType: Value(incomeType),
        amountMinorUnits: amountMinorUnits,
        paymentMethod: Value(paymentMethod),
        reference: reference == null || reference.trim().isEmpty
            ? const Value.absent()
            : Value(reference.trim()),
        notes: notes == null || notes.trim().isEmpty
            ? const Value.absent()
            : Value(notes.trim()),
        receivedAt: receivedAt == null
            ? const Value.absent()
            : Value(receivedAt),
      ),
    );
    successMessage = 'Income saved.';
    await initialise();
  }

  Future<void> addInventoryItem({
    required String name,
    required String unit,
    required int quantity,
    required int reorderLevel,
    required int costMinorUnits,
    required int sellingMinorUnits,
  }) async {
    _requireInventoryPermission();
    await _repository.addInventoryItem(
      InventoryItemsCompanion.insert(
        name: name.trim(),
        unit: Value(unit.trim().isEmpty ? 'pcs' : unit.trim()),
        quantity: Value(quantity),
        reorderLevel: Value(reorderLevel),
        costPerUnitMinorUnits: Value(costMinorUnits),
        sellingPriceMinorUnits: Value(sellingMinorUnits),
      ),
    );
    successMessage = 'Inventory item created.';
    await initialise();
  }

  Future<void> adjustStock({
    required int itemId,
    required int quantityChange,
    required String movementType,
    String? notes,
    int? purchaseCostTotalMinorUnits,
  }) async {
    _requireInventoryPermission();
    await _repository.adjustStock(
      itemId: itemId,
      quantityChange: quantityChange,
      movementType: movementType,
      notes: notes,
      purchaseCostTotalMinorUnits: purchaseCostTotalMinorUnits,
    );
    successMessage = 'Stock movement saved.';
    await initialise();
  }

  Future<List<InventoryMovement>> initialiseMovements(int itemId) =>
      _repository.getInventoryMovements(itemId);

  String categoryName(int? id) {
    if (id == null) return 'Uncategorised';
    for (final category in categories) {
      if (category.id == id) return category.name;
    }
    return 'Uncategorised';
  }

  List<InventoryItem> get lowStockItems => inventoryItems
      .where((item) => item.isActive && item.quantity <= item.reorderLevel)
      .toList();

  void _requireFinancePermission() {
    if (!canManageFinance) {
      throw StateError('Business finance management is not permitted.');
    }
  }

  void _requireInventoryPermission() {
    if (!canManageInventory) {
      throw StateError('Inventory management is not permitted.');
    }
  }
}
