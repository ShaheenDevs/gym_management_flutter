// ignore_for_file: use_build_context_synchronously

import 'package:flutter/material.dart';
import 'package:gym_management_flutter/database/app_database.dart';
import 'package:stacked/stacked.dart';

import '../../common/app_theme.dart';
import '../../common/preference_tab_bar.dart';
import 'business_viewmodel.dart';

List<Widget> _withDialogFieldSpacing(List<Widget> fields) {
  final spaced = <Widget>[];
  for (var index = 0; index < fields.length; index++) {
    if (index > 0) spaced.add(const SizedBox(height: 12));
    spaced.add(fields[index]);
  }
  return spaced;
}

class BusinessView extends StackedView<BusinessViewModel> {
  const BusinessView({super.key});

  @override
  Widget builder(BuildContext context, BusinessViewModel vm, Widget? child) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final cardTheme = Theme.of(context).cardTheme.copyWith(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: BorderSide(
          color: Colors.white.withValues(alpha: dark ? 0.12 : 0.72),
        ),
      ),
    );
    return DefaultTabController(
      length: 4,
      child: Scaffold(
        extendBodyBehindAppBar: true,
        appBar: AppBar(
          title: const Text('Business & Inventory'),
          toolbarHeight: kToolbarHeight,
          bottom: PreferenceTabBar(
            showIcons: vm.showTabIcons,
            isScrollable: true,
            tabs: const [
              PreferenceTab(
                label: 'Expenses',
                icon: Icons.receipt_long_rounded,
              ),
              PreferenceTab(label: 'Income', icon: Icons.trending_up_rounded),
              PreferenceTab(
                label: 'Inventory',
                icon: Icons.inventory_2_rounded,
              ),
              PreferenceTab(label: 'Reports', icon: Icons.analytics_rounded),
            ],
          ),
          actions: [
            IconButton(
              tooltip: 'Refresh',
              onPressed: vm.isBusy ? null : vm.initialise,
              icon: const Icon(Icons.refresh_rounded),
            ),
          ],
        ),
        body: Stack(
          children: [
            const _BusinessBackdrop(),
            SafeArea(
              child:
                  vm.isBusy &&
                      vm.summary == null &&
                      vm.inventoryValuation == null
                  ? const Center(child: CircularProgressIndicator())
                  : Column(
                      children: [
                        if (vm.errorMessage != null)
                          Padding(
                            padding: const EdgeInsets.all(12),
                            child: Text(
                              vm.errorMessage!,
                              style: const TextStyle(color: Colors.red),
                            ),
                          ),
                        if (vm.tabPreferenceErrorMessage != null)
                          Padding(
                            padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
                            child: Text(
                              vm.tabPreferenceErrorMessage!,
                              style: TextStyle(
                                color: Theme.of(context).colorScheme.error,
                              ),
                            ),
                          ),
                        if (vm.successMessage != null)
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 5,
                            ),
                            child: Text(
                              vm.successMessage!,
                              style: TextStyle(
                                color: dark ? Colors.greenAccent : Colors.green,
                              ),
                            ),
                          ),
                        _BusinessOverviewPanel(vm: vm, isDark: dark),
                        if (vm.summary != null)
                          _SummaryStrip(vm: vm, isDark: dark),
                        Expanded(
                          child: Theme(
                            data: Theme.of(
                              context,
                            ).copyWith(cardTheme: cardTheme),
                            child: TabBarView(
                              children: [
                                _expensesTab(context, vm),
                                _incomeTab(context, vm),
                                _inventoryTab(context, vm),
                                _reportsTab(context, vm),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _expensesTab(BuildContext context, BusinessViewModel vm) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _SectionHeading(
          title: 'Expenses · ${vm.monthLabel}',
          action: Wrap(
            spacing: 8,
            children: [
              OutlinedButton.icon(
                onPressed: vm.canManageFinance
                    ? () => _addCategory(context, vm)
                    : null,
                icon: const Icon(Icons.category_outlined),
                label: const Text('Category'),
              ),
              FilledButton.icon(
                onPressed: vm.canManageFinance
                    ? () => _addExpense(context, vm)
                    : null,
                icon: const Icon(Icons.add_rounded),
                label: const Text('Add expense'),
              ),
            ],
          ),
        ),
        if (vm.expenses.isEmpty)
          const _EmptyBusinessState('No expenses recorded for this month.')
        else
          ...vm.expenses.map(
            (expense) => Card(
              child: ListTile(
                leading: const CircleAvatar(
                  backgroundColor: Color(0xFFF8DCE9),
                  child: Icon(
                    Icons.south_west_rounded,
                    color: Color(0xFFAA5478),
                  ),
                ),
                title: Text(
                  expense.title,
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                subtitle: Text(
                  '${vm.categoryName(expense.categoryId)} • ${expense.paymentMethod} • ${_date(expense.spentAt)}${expense.vendor == null ? '' : ' • ${expense.vendor}'}',
                ),
                isThreeLine: expense.vendor != null,
                trailing: Text(
                  _money(expense.amountMinorUnits),
                  style: const TextStyle(
                    fontWeight: FontWeight.w900,
                    color: Color(0xFFB65F76),
                  ),
                ),
              ),
            ),
          ),
        const SizedBox(height: 18),
        _SectionHeading(
          title: 'Recurring expenses',
          action: FilledButton.icon(
            onPressed: vm.canManageFinance
                ? () => _addRecurringExpense(context, vm)
                : null,
            icon: const Icon(Icons.repeat_rounded),
            label: const Text('Add schedule'),
          ),
        ),
        if (vm.recurringTemplates.isEmpty)
          const _EmptyBusinessState(
            'No recurring expense schedules configured.',
          )
        else
          ...vm.recurringTemplates.map(
            (template) => Card(
              child: ListTile(
                leading: const Icon(Icons.event_repeat_rounded),
                title: Text(
                  template.title,
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                subtitle: Text(
                  '${_money(template.amountMinorUnits)} • ${template.frequency} • Next: ${_date(template.nextDueAt)}',
                ),
                trailing: Switch(
                  value: template.isActive,
                  onChanged: vm.canManageFinance
                      ? (active) => _run(
                          context,
                          () =>
                              vm.setRecurringExpenseActive(template.id, active),
                        )
                      : null,
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _incomeTab(BuildContext context, BusinessViewModel vm) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _SectionHeading(
          title: 'Income · ${vm.monthLabel}',
          action: FilledButton.icon(
            onPressed: vm.canManageFinance
                ? () => _addIncome(context, vm)
                : null,
            icon: const Icon(Icons.add_rounded),
            label: const Text('Add income'),
          ),
        ),
        if (vm.incomeEntries.isEmpty)
          const _EmptyBusinessState(
            'No income entries recorded for this month.',
          )
        else
          ...vm.incomeEntries.map(
            (entry) => Card(
              child: ListTile(
                leading: const CircleAvatar(
                  backgroundColor: Color(0xFFDDF3E9),
                  child: Icon(
                    Icons.north_east_rounded,
                    color: Color(0xFF398A68),
                  ),
                ),
                title: Text(
                  entry.title,
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                subtitle: Text(
                  '${entry.incomeType.replaceAll('_', ' ')} • ${entry.paymentMethod} • ${_date(entry.receivedAt)}',
                ),
                trailing: Text(
                  _money(entry.amountMinorUnits),
                  style: const TextStyle(
                    fontWeight: FontWeight.w900,
                    color: Color(0xFF398A68),
                  ),
                ),
              ),
            ),
          ),
        const SizedBox(height: 12),
        const Text(
          'Membership subscription payments remain in the Payments ledger. Add only other income here to avoid double counting.',
          style: TextStyle(fontSize: 12, color: AppTheme.mutedInk),
        ),
      ],
    );
  }

  Widget _inventoryTab(BuildContext context, BusinessViewModel vm) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _SectionHeading(
          title: 'Stock & supplies',
          action: FilledButton.icon(
            onPressed: vm.canManageInventory
                ? () => _addItem(context, vm)
                : null,
            icon: const Icon(Icons.add_rounded),
            label: const Text('New item'),
          ),
        ),
        if (vm.lowStockItems.isNotEmpty)
          Card(
            color: const Color(0xFFFFE8D7),
            child: ListTile(
              leading: const Icon(
                Icons.warning_amber_rounded,
                color: Color(0xFF9A5A24),
              ),
              title: Text(
                '${vm.lowStockItems.length} item(s) at or below reorder level',
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF7B481F),
                ),
              ),
              subtitle: Text(
                vm.lowStockItems.map((item) => item.name).join(', '),
                style: const TextStyle(color: Color(0xFF7B481F)),
              ),
            ),
          ),
        if (vm.inventoryItems.isEmpty)
          const _EmptyBusinessState(
            'No inventory items yet. Add equipment or sale products.',
          )
        else
          ...vm.inventoryItems.map(
            (item) => Card(
              child: ExpansionTile(
                leading: CircleAvatar(
                  backgroundColor: item.quantity <= item.reorderLevel
                      ? const Color(0xFFFFE8D7)
                      : const Color(0xFFE1E6FF),
                  child: Icon(
                    Icons.inventory_2_rounded,
                    color: item.quantity <= item.reorderLevel
                        ? const Color(0xFF9A5A24)
                        : AppTheme.blue,
                  ),
                ),
                title: Text(
                  item.name,
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                subtitle: Text(
                  'Stock: ${item.quantity} ${item.unit} • Reorder at: ${item.reorderLevel}',
                ),
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Cost: ${_money(item.costPerUnitMinorUnits)} each\\nSale: ${_money(item.sellingPriceMinorUnits)} each',
                          ),
                        ),
                        OutlinedButton.icon(
                          onPressed: vm.canManageInventory
                              ? () => _adjustStock(context, vm, item.id)
                              : null,
                          icon: const Icon(Icons.swap_vert_rounded),
                          label: const Text('Adjust stock'),
                        ),
                      ],
                    ),
                  ),
                  const Padding(
                    padding: EdgeInsets.fromLTRB(16, 4, 16, 4),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        'STOCK MOVEMENT HISTORY',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: AppTheme.mutedInk,
                        ),
                      ),
                    ),
                  ),
                  FutureBuilder<List<InventoryMovement>>(
                    future: vm.initialiseMovements(item.id),
                    builder: (context, snapshot) {
                      if (snapshot.connectionState == ConnectionState.waiting) {
                        return const Padding(
                          padding: EdgeInsets.all(12),
                          child: LinearProgressIndicator(),
                        );
                      }
                      final movements = snapshot.data ?? [];
                      if (movements.isEmpty) {
                        return const ListTile(
                          dense: true,
                          title: Text('No stock movements recorded yet.'),
                        );
                      }
                      return Column(
                        children: movements
                            .take(8)
                            .map(
                              (movement) => ListTile(
                                dense: true,
                                leading: Icon(
                                  movement.quantityChange > 0
                                      ? Icons.add_circle_outline
                                      : Icons.remove_circle_outline,
                                  color: movement.quantityChange > 0
                                      ? const Color(0xFF398A68)
                                      : const Color(0xFFB65F76),
                                ),
                                title: Text(
                                  '${movement.movementType.replaceAll('_', ' ')} • ${movement.quantityChange > 0 ? '+' : ''}${movement.quantityChange} ${item.unit}',
                                ),
                                subtitle: Text(
                                  '${_date(movement.occurredAt)}${movement.costOfGoodsSoldMinorUnits == null ? '' : ' • COGS: ${_money(movement.costOfGoodsSoldMinorUnits!)}'}${movement.purchaseCostTotalMinorUnits == null ? '' : ' • Purchase: ${_money(movement.purchaseCostTotalMinorUnits!)}'}${movement.notes == null ? '' : ' • ${movement.notes}'}',
                                ),
                              ),
                            )
                            .toList(),
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _reportsTab(BuildContext context, BusinessViewModel vm) {
    final summary = vm.summary;
    final valuation = vm.inventoryValuation;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (vm.canManageFinance) ...[
          _SectionHeading(
            title: 'Operating result report · ${vm.monthLabel}',
            action: const SizedBox.shrink(),
          ),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'CASH FLOW SUMMARY',
                    style: TextStyle(
                      fontWeight: FontWeight.w900,
                      letterSpacing: .7,
                    ),
                  ),
                  const SizedBox(height: 10),
                  _reportLine(
                    'Membership collections',
                    _money(summary?.membershipCollectionsMinorUnits ?? 0),
                  ),
                  _reportLine(
                    'Refunds processed',
                    '- ${_money(summary?.refundsMinorUnits ?? 0)}',
                  ),
                  _reportLine(
                    'Other income',
                    _money(summary?.otherIncomeMinorUnits ?? 0),
                  ),
                  const Divider(height: 20),
                  _reportLine(
                    'Net income after refunds',
                    _money(summary?.incomeMinorUnits ?? 0),
                    strong: true,
                  ),
                  _reportLine(
                    'Inventory cost of goods sold',
                    '- ${_money(summary?.costOfGoodsSoldMinorUnits ?? 0)}',
                  ),
                  _reportLine(
                    'Operating expenses',
                    '- ${_money(summary?.expenseMinorUnits ?? 0)}',
                  ),
                  const Divider(height: 20),
                  _reportLine(
                    'Net operating result',
                    _money(summary?.netMinorUnits ?? 0),
                    strong: true,
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Management summary combining recorded collections, refunds, other income, sale COGS and operating expenses. COGS uses weighted-average stock cost at sale time; this is not a formal cash-flow statement or accrual-based financial statement.',
                    style: TextStyle(fontSize: 11, color: AppTheme.mutedInk),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          const _SectionHeading(
            title: 'Expense breakdown',
            action: SizedBox.shrink(),
          ),
          if (vm.expenseBreakdown.isEmpty)
            const _EmptyBusinessState(
              'No expense categories have entries in this month.',
            )
          else
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  children: vm.expenseBreakdown.map((entry) {
                    final total = summary?.expenseMinorUnits ?? 0;
                    final share = total <= 0
                        ? 0.0
                        : entry.amountMinorUnits / total;
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 7),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  entry.categoryName,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              Text(
                                _money(entry.amountMinorUnits),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 5),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(20),
                            child: LinearProgressIndicator(
                              value: share.clamp(0.0, 1.0).toDouble(),
                              minHeight: 7,
                              backgroundColor: const Color(0xFFE9E7F1),
                            ),
                          ),
                          Align(
                            alignment: Alignment.centerRight,
                            child: Text(
                              '${(share * 100).toStringAsFixed(1)}%',
                              style: const TextStyle(
                                fontSize: 11,
                                color: AppTheme.mutedInk,
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  }).toList(),
                ),
              ),
            ),
        ],
        if (vm.canManageInventory) ...[
          const SizedBox(height: 14),
          const _SectionHeading(
            title: 'Inventory valuation',
            action: SizedBox.shrink(),
          ),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  _reportLine(
                    'Inventory items',
                    '${valuation?.itemCount ?? 0}',
                  ),
                  _reportLine(
                    'Units in stock',
                    '${valuation?.totalUnits ?? 0}',
                  ),
                  _reportLine(
                    'Stock value at cost',
                    _money(valuation?.costValueMinorUnits ?? 0),
                    strong: true,
                  ),
                  _reportLine(
                    'Potential retail value',
                    _money(valuation?.retailValueMinorUnits ?? 0),
                  ),
                  const Divider(height: 20),
                  _reportLine(
                    'Potential gross margin',
                    _money(valuation?.potentialMarginMinorUnits ?? 0),
                    strong: true,
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Estimated value of current stock using saved unit cost and selling prices. Potential margin is not realized profit and excludes operating costs.',
                    style: TextStyle(fontSize: 11, color: AppTheme.mutedInk),
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }

  Future<void> _addCategory(BuildContext context, BusinessViewModel vm) async {
    final name = TextEditingController();
    final result = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('New expense category'),
        content: TextField(
          controller: name,
          autofocus: true,
          decoration: const InputDecoration(labelText: 'Category name'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, name.text),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (result != null && result.trim().isNotEmpty) {
      await _run(context, () => vm.addCategory(result));
    }
  }

  Future<void> _addRecurringExpense(
    BuildContext context,
    BusinessViewModel vm,
  ) async {
    final title = TextEditingController();
    final amount = TextEditingController();
    String frequency = 'monthly';
    DateTime dueAt = vm.defaultEntryDate;
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          title: const Text('Create recurring expense'),
          content: SizedBox(
            width: 420,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: title,
                  decoration: const InputDecoration(labelText: 'Expense title'),
                ),
                TextField(
                  controller: amount,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: const InputDecoration(labelText: 'Amount (PKR)'),
                ),
                DropdownButtonFormField<String>(
                  initialValue: frequency,
                  decoration: const InputDecoration(labelText: 'Repeat'),
                  items: const [
                    DropdownMenuItem(value: 'weekly', child: Text('Weekly')),
                    DropdownMenuItem(value: 'monthly', child: Text('Monthly')),
                    DropdownMenuItem(
                      value: 'quarterly',
                      child: Text('Quarterly'),
                    ),
                    DropdownMenuItem(value: 'yearly', child: Text('Yearly')),
                  ],
                  onChanged: (value) =>
                      setState(() => frequency = value ?? 'monthly'),
                ),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: () async {
                      final picked = await showDatePicker(
                        context: dialogContext,
                        initialDate: dueAt,
                        firstDate: DateTime(2000),
                        lastDate: DateTime(2100),
                      );
                      if (picked != null) setState(() => dueAt = picked);
                    },
                    icon: const Icon(Icons.calendar_month_rounded),
                    label: Text('First due: ${_date(dueAt)}'),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Save schedule'),
            ),
          ],
        ),
      ),
    );
    if (saved == true) {
      final parsed = _minor(amount.text);
      if (title.text.trim().isEmpty || parsed == null || parsed <= 0) {
        _message(context, 'Enter a title and a valid positive amount.');
        return;
      }
      await _run(
        context,
        () => vm.addRecurringExpense(
          title: title.text,
          amountMinorUnits: parsed,
          frequency: frequency,
          nextDueAt: dueAt,
          paymentMethod: 'cash',
        ),
      );
    }
  }

  Future<void> _addExpense(BuildContext context, BusinessViewModel vm) async {
    final title = TextEditingController();
    final amount = TextEditingController();
    final vendor = TextEditingController();
    final notes = TextEditingController();
    int? categoryId;
    String method = 'cash';
    DateTime spentAt = vm.defaultEntryDate;
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          title: const Text('Record expense'),
          content: SizedBox(
            width: 440,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: title,
                    decoration: const InputDecoration(
                      labelText: 'Expense title',
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: amount,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: const InputDecoration(
                      labelText: 'Amount (PKR)',
                    ),
                  ),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      onPressed: () async {
                        final picked = await showDatePicker(
                          context: dialogContext,
                          initialDate: spentAt,
                          firstDate: DateTime(2000),
                          lastDate: DateTime.now(),
                        );
                        if (picked != null) setState(() => spentAt = picked);
                      },
                      icon: const Icon(Icons.calendar_month_rounded),
                      label: Text('Expense date: ${_date(spentAt)}'),
                    ),
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<int?>(
                    initialValue: categoryId,
                    decoration: const InputDecoration(labelText: 'Category'),
                    items: [
                      const DropdownMenuItem<int?>(
                        value: null,
                        child: Text('Uncategorised'),
                      ),
                      ...vm.categories.map(
                        (c) => DropdownMenuItem<int?>(
                          value: c.id,
                          child: Text(c.name),
                        ),
                      ),
                    ],
                    onChanged: (value) => setState(() => categoryId = value),
                  ),
                  const SizedBox(height: 10),
                  _methodDropdown(
                    method,
                    (value) => setState(() => method = value),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: vendor,
                    decoration: const InputDecoration(
                      labelText: 'Vendor (optional)',
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: notes,
                    decoration: const InputDecoration(
                      labelText: 'Notes (optional)',
                    ),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Save expense'),
            ),
          ],
        ),
      ),
    );
    if (saved == true) {
      final parsed = _minor(amount.text);
      if (title.text.trim().isEmpty || parsed == null || parsed <= 0) {
        _message(context, 'Enter a title and a valid positive amount.');
        return;
      }
      await _run(
        context,
        () => vm.addExpense(
          title: title.text,
          amountMinorUnits: parsed,
          categoryId: categoryId,
          paymentMethod: method,
          vendor: vendor.text,
          notes: notes.text,
          spentAt: spentAt,
        ),
      );
    }
  }

  Future<void> _addIncome(BuildContext context, BusinessViewModel vm) async {
    final title = TextEditingController();
    final amount = TextEditingController();
    final reference = TextEditingController();
    String type = 'other';
    String method = 'cash';
    DateTime receivedAt = vm.defaultEntryDate;
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          title: const Text('Record income'),
          content: SizedBox(
            width: 440,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: title,
                    decoration: const InputDecoration(
                      labelText: 'Income title',
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: amount,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: const InputDecoration(
                      labelText: 'Amount (PKR)',
                    ),
                  ),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      onPressed: () async {
                        final picked = await showDatePicker(
                          context: dialogContext,
                          initialDate: receivedAt,
                          firstDate: DateTime(2000),
                          lastDate: DateTime.now(),
                        );
                        if (picked != null) setState(() => receivedAt = picked);
                      },
                      icon: const Icon(Icons.calendar_month_rounded),
                      label: Text('Income date: ${_date(receivedAt)}'),
                    ),
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    initialValue: type,
                    decoration: const InputDecoration(labelText: 'Income type'),
                    items: const [
                      DropdownMenuItem(
                        value: 'personal_training',
                        child: Text('Personal training'),
                      ),
                      DropdownMenuItem(
                        value: 'product_sale',
                        child: Text('Product sale'),
                      ),
                      DropdownMenuItem(value: 'other', child: Text('Other')),
                    ],
                    onChanged: (value) =>
                        setState(() => type = value ?? 'other'),
                  ),
                  const SizedBox(height: 10),
                  _methodDropdown(
                    method,
                    (value) => setState(() => method = value),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: reference,
                    decoration: const InputDecoration(
                      labelText: 'Reference (optional)',
                    ),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Save income'),
            ),
          ],
        ),
      ),
    );
    if (saved == true) {
      final parsed = _minor(amount.text);
      if (title.text.trim().isEmpty || parsed == null || parsed <= 0) {
        _message(context, 'Enter a title and a valid positive amount.');
        return;
      }
      await _run(
        context,
        () => vm.addIncome(
          title: title.text,
          incomeType: type,
          amountMinorUnits: parsed,
          paymentMethod: method,
          reference: reference.text,
          receivedAt: receivedAt,
        ),
      );
    }
  }

  Future<void> _addItem(BuildContext context, BusinessViewModel vm) async {
    final name = TextEditingController();
    final unit = TextEditingController(text: 'pcs');
    final quantity = TextEditingController(text: '0');
    final reorder = TextEditingController(text: '0');
    final cost = TextEditingController(text: '0');
    final selling = TextEditingController(text: '0');
    final saved = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Add inventory item'),
        content: SizedBox(
          width: 440,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: _withDialogFieldSpacing([
                TextField(
                  controller: name,
                  decoration: const InputDecoration(labelText: 'Item name'),
                ),
                TextField(
                  controller: unit,
                  decoration: const InputDecoration(
                    labelText: 'Unit (pcs, kg, bottle...)',
                  ),
                ),
                TextField(
                  controller: quantity,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Opening quantity',
                  ),
                ),
                TextField(
                  controller: reorder,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Reorder level'),
                ),
                TextField(
                  controller: cost,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: const InputDecoration(
                    labelText: 'Cost per unit (PKR)',
                  ),
                ),
                TextField(
                  controller: selling,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: const InputDecoration(
                    labelText: 'Selling price per unit (PKR)',
                  ),
                ),
              ]),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Save item'),
          ),
        ],
      ),
    );
    if (saved == true) {
      final q = int.tryParse(quantity.text);
      final r = int.tryParse(reorder.text);
      final c = _minor(cost.text);
      final s = _minor(selling.text);
      if (name.text.trim().isEmpty ||
          q == null ||
          r == null ||
          q < 0 ||
          r < 0 ||
          c == null ||
          s == null ||
          c < 0 ||
          s < 0) {
        _message(
          context,
          'Enter valid item details and non-negative quantities/prices.',
        );
        return;
      }
      await _run(
        context,
        () => vm.addInventoryItem(
          name: name.text,
          unit: unit.text,
          quantity: q,
          reorderLevel: r,
          costMinorUnits: c,
          sellingMinorUnits: s,
        ),
      );
    }
  }

  Future<void> _adjustStock(
    BuildContext context,
    BusinessViewModel vm,
    int itemId,
  ) async {
    final quantity = TextEditingController(text: '1');
    final purchaseCost = TextEditingController();
    final notes = TextEditingController();
    String type = 'purchase';
    final saved = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          title: const Text('Adjust stock'),
          content: SizedBox(
            width: 400,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  initialValue: type,
                  decoration: const InputDecoration(labelText: 'Movement type'),
                  items: const [
                    DropdownMenuItem(
                      value: 'purchase',
                      child: Text('Purchase / stock in'),
                    ),
                    DropdownMenuItem(
                      value: 'sale',
                      child: Text('Sale / stock out'),
                    ),
                    DropdownMenuItem(
                      value: 'damaged',
                      child: Text('Damaged / stock out'),
                    ),
                    DropdownMenuItem(
                      value: 'adjustment',
                      child: Text('Adjustment (+ or -)'),
                    ),
                  ],
                  onChanged: (value) =>
                      setState(() => type = value ?? 'purchase'),
                ),
                TextField(
                  controller: quantity,
                  keyboardType: const TextInputType.numberWithOptions(
                    signed: true,
                  ),
                  decoration: const InputDecoration(
                    labelText: 'Quantity change (use negative for stock out)',
                  ),
                ),
                if (type == 'purchase')
                  TextField(
                    controller: purchaseCost,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: const InputDecoration(
                      labelText: 'Total purchase cost (PKR, optional)',
                    ),
                  ),
                TextField(
                  controller: notes,
                  decoration: const InputDecoration(
                    labelText: 'Notes (optional)',
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Save movement'),
            ),
          ],
        ),
      ),
    );
    if (saved == true) {
      final change = int.tryParse(quantity.text);
      final validSign = type == 'purchase'
          ? (change != null && change > 0)
          : type == 'adjustment'
          ? (change != null && change != 0)
          : (change != null && change < 0);
      if (!validSign) {
        _message(
          context,
          'Use a positive quantity for purchases and a negative quantity for sales/damaged stock.',
        );
        return;
      }
      final purchaseTotal = purchaseCost.text.trim().isEmpty
          ? null
          : _minor(purchaseCost.text);
      if (type == 'purchase' &&
          purchaseCost.text.trim().isNotEmpty &&
          (purchaseTotal == null || purchaseTotal <= 0)) {
        _message(context, 'Enter a valid positive total purchase cost.');
        return;
      }
      await _run(
        context,
        () => vm.adjustStock(
          itemId: itemId,
          quantityChange: change,
          movementType: type,
          notes: notes.text,
          purchaseCostTotalMinorUnits: purchaseTotal,
        ),
      );
    }
  }

  Future<void> _run(
    BuildContext context,
    Future<void> Function() action,
  ) async {
    try {
      await action();
      if (context.mounted) _message(context, 'Saved successfully.');
    } catch (error) {
      if (context.mounted) {
        _message(context, 'Could not save: ${error.toString()}');
      }
    }
  }

  void _message(BuildContext context, String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  BusinessViewModel viewModelBuilder(BuildContext context) =>
      BusinessViewModel();

  @override
  void onViewModelReady(BusinessViewModel viewModel) => viewModel.initialise();
}

class _BusinessOverviewPanel extends StatelessWidget {
  const _BusinessOverviewPanel({required this.vm, required this.isDark});

  final BusinessViewModel vm;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: isDark
              ? const Color(0xFF302B49).withValues(alpha: 0.82)
              : Colors.white.withValues(alpha: 0.72),
          borderRadius: BorderRadius.circular(26),
          border: Border.all(
            color: Colors.white.withValues(alpha: isDark ? 0.14 : 0.8),
          ),
          boxShadow: [
            BoxShadow(
              color: AppTheme.ink.withValues(alpha: isDark ? 0.12 : 0.07),
              blurRadius: 22,
              offset: const Offset(0, 9),
            ),
          ],
        ),
        child: Column(
          children: [
            Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(16),
                    gradient: const LinearGradient(
                      colors: [AppTheme.blue, AppTheme.lavender],
                    ),
                  ),
                  child: const Icon(
                    Icons.insights_rounded,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(width: 13),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'BUSINESS OVERVIEW',
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: isDark ? Colors.white60 : AppTheme.mutedInk,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.1,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        'Your business at a glance',
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(
                              color: isDark ? Colors.white : AppTheme.ink,
                              fontWeight: FontWeight.w900,
                            ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: isDark
                    ? Colors.white.withValues(alpha: 0.07)
                    : AppTheme.blue.withValues(alpha: 0.09),
                borderRadius: BorderRadius.circular(18),
              ),
              child: Row(
                children: [
                  IconButton.filledTonal(
                    tooltip: 'Previous month',
                    onPressed: vm.isBusy ? null : () => vm.changeMonth(-1),
                    icon: const Icon(Icons.chevron_left_rounded),
                  ),
                  Expanded(
                    child: Column(
                      children: [
                        Text(
                          'REPORTING PERIOD',
                          style: Theme.of(context).textTheme.labelSmall
                              ?.copyWith(
                                color: isDark
                                    ? Colors.white60
                                    : AppTheme.mutedInk,
                                letterSpacing: 0.8,
                                fontWeight: FontWeight.w700,
                              ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          vm.monthLabel,
                          style: Theme.of(context).textTheme.titleSmall
                              ?.copyWith(
                                color: isDark ? Colors.white : AppTheme.ink,
                                fontWeight: FontWeight.w900,
                              ),
                        ),
                      ],
                    ),
                  ),
                  IconButton.filledTonal(
                    tooltip: 'Next month',
                    onPressed: vm.isBusy || !vm.canAdvanceMonth
                        ? null
                        : () => vm.changeMonth(1),
                    icon: const Icon(Icons.chevron_right_rounded),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SummaryStrip extends StatelessWidget {
  const _SummaryStrip({required this.vm, required this.isDark});

  final BusinessViewModel vm;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    final summary = vm.summary!;
    return SizedBox(
      height: 108,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 2, 16, 10),
        scrollDirection: Axis.horizontal,
        children: [
          _SummaryCard(
            label: 'Income',
            value: _money(summary.incomeMinorUnits),
            color: const Color(0xFF5FAE8C),
            icon: Icons.trending_up_rounded,
            isDark: isDark,
          ),
          const SizedBox(width: 10),
          _SummaryCard(
            label: 'Expenses',
            value: _money(summary.expenseMinorUnits),
            color: const Color(0xFFD77D9D),
            icon: Icons.trending_down_rounded,
            isDark: isDark,
          ),
          const SizedBox(width: 10),
          _SummaryCard(
            label: 'Net operating',
            value: _money(summary.netMinorUnits),
            color: summary.netMinorUnits >= 0
                ? const Color(0xFF648FD4)
                : const Color(0xFFBE754F),
            icon: Icons.account_balance_wallet_rounded,
            isDark: isDark,
          ),
        ],
      ),
    );
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({
    required this.label,
    required this.value,
    required this.color,
    required this.icon,
    required this.isDark,
  });

  final String label;
  final String value;
  final Color color;
  final IconData icon;
  final bool isDark;

  @override
  Widget build(BuildContext context) => Container(
    width: 208,
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
    decoration: BoxDecoration(
      color: isDark
          ? const Color(0xFF302B49).withValues(alpha: 0.84)
          : Colors.white.withValues(alpha: 0.78),
      borderRadius: BorderRadius.circular(22),
      border: Border.all(
        color: Colors.white.withValues(alpha: isDark ? 0.12 : 0.8),
      ),
      boxShadow: [
        BoxShadow(
          color: AppTheme.ink.withValues(alpha: isDark ? 0.09 : 0.04),
          blurRadius: 14,
          offset: const Offset(0, 5),
        ),
      ],
    ),
    child: Row(
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.18),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Icon(icon, color: color, size: 21),
        ),
        const SizedBox(width: 11),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                label,
                style: TextStyle(
                  fontSize: 11,
                  color: isDark ? Colors.white60 : AppTheme.mutedInk,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w900,
                  color: color,
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class _SectionHeading extends StatelessWidget {
  const _SectionHeading({required this.title, required this.action});
  final String title;
  final Widget action;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 8,
      runSpacing: 8,
      children: [
        Text(
          title,
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
        ),
        action,
      ],
    ),
  );
}

class _EmptyBusinessState extends StatelessWidget {
  const _EmptyBusinessState(this.message);
  final String message;
  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(22),
      child: Center(child: Text(message, textAlign: TextAlign.center)),
    ),
  );
}

class _BusinessBackdrop extends StatelessWidget {
  const _BusinessBackdrop();
  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: dark
              ? const [Color(0xFF211D3B), Color(0xFF332442), Color(0xFF202D4C)]
              : const [Color(0xFFD9D2FF), Color(0xFFF4D5F0), Color(0xFFD5E3FF)],
        ),
      ),
      child: const SizedBox.expand(),
    );
  }
}

Widget _methodDropdown(String value, ValueChanged<String> onChanged) =>
    DropdownButtonFormField<String>(
      initialValue: value,
      decoration: const InputDecoration(labelText: 'Payment method'),
      items: const [
        DropdownMenuItem(value: 'cash', child: Text('Cash')),
        DropdownMenuItem(value: 'card', child: Text('Card')),
        DropdownMenuItem(value: 'bank_transfer', child: Text('Bank transfer')),
        DropdownMenuItem(value: 'online', child: Text('Online')),
      ],
      onChanged: (next) => onChanged(next ?? 'cash'),
    );

int? _minor(String value) {
  final parsed = double.tryParse(value.trim());
  if (parsed == null || !parsed.isFinite) return null;
  return (parsed * 100).round();
}

Widget _reportLine(String label, String value, {bool strong = false}) =>
    Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                fontWeight: strong ? FontWeight.w900 : FontWeight.w500,
              ),
            ),
          ),
          Text(value, style: const TextStyle(fontWeight: FontWeight.w900)),
        ],
      ),
    );

String _money(int minor) => 'PKR ${(minor / 100).toStringAsFixed(2)}';
String _date(DateTime value) =>
    '${value.day.toString().padLeft(2, '0')}/${value.month.toString().padLeft(2, '0')}/${value.year}';
