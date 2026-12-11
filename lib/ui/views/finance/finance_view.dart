import 'package:flutter/material.dart';
import 'package:gym_management_flutter/app/app.locator.dart';
import 'package:gym_management_flutter/auth/auth_session_service.dart';
import 'package:gym_management_flutter/auth/role_permissions.dart';
import 'package:gym_management_flutter/database/app_database.dart';
import 'package:gym_management_flutter/services/finance_document_service.dart';
import 'package:stacked/stacked.dart';
import '../../common/app_theme.dart';
import 'finance_viewmodel.dart';

class FinanceView extends StackedView<FinanceViewModel> {
  const FinanceView({super.key});
  @override
  Widget builder(BuildContext context, FinanceViewModel vm, Widget? child) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    if (!locator<AuthSessionService>().can(AppPermission.managePayments)) {
      return const Scaffold(
        body: Center(
          child: Text('You do not have permission to manage payments.'),
        ),
      );
    }
    return Scaffold(
      appBar: AppBar(
        title: const Text('Subscriptions & payments'),
        actions: [
          IconButton(
            onPressed: vm.isBusy ? null : vm.initialise,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: vm.members.isEmpty || vm.plans.isEmpty
            ? null
            : () => _newSubscription(context, vm),
        icon: const Icon(Icons.add_rounded),
        label: const Text('New subscription'),
      ),
      body: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: dark
                ? const [
                    Color(0xFF211D3B),
                    Color(0xFF332442),
                    Color(0xFF202D4C),
                  ]
                : const [
                    Color(0xFFD9D2FF),
                    Color(0xFFF4D5F0),
                    Color(0xFFD5E3FF),
                  ],
          ),
        ),
        child: SafeArea(
          child: vm.isBusy && vm.invoices.isEmpty && vm.subscriptions.isEmpty
              ? const Center(child: CircularProgressIndicator())
              : vm.errorMessage != null
              ? Center(child: Text(vm.errorMessage!))
              : ListView(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
                  children: [
                    _heading(context, 'COLLECTION SUMMARY'),
                    _collectionSummary(vm),
                    const SizedBox(height: 18),
                    _heading(context, 'DATE-RANGE COLLECTION REPORT'),
                    _CollectionReport(vm: vm),
                    const SizedBox(height: 18),
                    _heading(context, 'SUBSCRIPTIONS'),
                    if (vm.subscriptions.isEmpty)
                      const _EmptyPanel('No subscriptions created yet.'),
                    ...vm.subscriptions.map(
                      (s) => Card(
                        color: dark
                            ? const Color(0xFF302B49).withValues(alpha: .84)
                            : Colors.white.withValues(alpha: .82),
                        child: ListTile(
                          leading: const CircleAvatar(
                            backgroundColor: AppTheme.lavender,
                            child: Icon(
                              Icons.card_membership_rounded,
                              color: Colors.white,
                            ),
                          ),
                          title: Text(
                            vm.memberName(s.memberId),
                            style: const TextStyle(fontWeight: FontWeight.w800),
                          ),
                          subtitle: Text(
                            'Subscription #' +
                                s.id.toString() +
                                ' • ' +
                                s.status.toUpperCase() +
                                '\n' +
                                _date(s.startDate) +
                                ' – ' +
                                _date(s.endDate) +
                                (s.renewedFromSubscriptionId == null
                                    ? ''
                                    : '\nRenewal of #' +
                                          s.renewedFromSubscriptionId
                                              .toString()),
                          ),
                          isThreeLine: true,
                          trailing: PopupMenuButton<String>(
                            onSelected: (status) async {
                              try {
                                if (status == 'renew') {
                                  await vm.renewSubscription(
                                    subscriptionId: s.id,
                                  );
                                } else {
                                  await locator<AppDatabase>().subscriptionDao
                                      .setStatus(s.id, status);
                                  await vm.initialise();
                                }
                              } catch (error) {
                                if (context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(
                                        'Could not update subscription: ' +
                                            error.toString(),
                                      ),
                                    ),
                                  );
                                }
                              }
                            },
                            itemBuilder: (_) => [
                              if (s.status != 'paused')
                                const PopupMenuItem(
                                  value: 'paused',
                                  child: Text('Pause'),
                                ),
                              if (s.status == 'paused')
                                const PopupMenuItem(
                                  value: 'active',
                                  child: Text('Resume'),
                                ),
                              if (s.status != 'cancelled' &&
                                  s.status != 'expired')
                                const PopupMenuItem(
                                  value: 'cancelled',
                                  child: Text('Cancel'),
                                ),
                              if (s.status != 'paused')
                                const PopupMenuItem(
                                  value: 'renew',
                                  child: Text('Create renewal'),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 18),
                    _heading(context, 'INVOICES & OUTSTANDING BALANCES'),
                    if (vm.invoices.isEmpty)
                      const _EmptyPanel(
                        'Invoices appear after creating a subscription.',
                      ),
                    ...vm.invoices.map((invoice) {
                      final invoicePayments = vm.payments
                          .where(
                            (p) =>
                                p.invoiceId == invoice.id &&
                                p.status == 'completed',
                          )
                          .toList();
                      final grossPaid = invoicePayments.fold<int>(
                        0,
                        (sum, p) => sum + p.amountMinorUnits,
                      );
                      final refunded = vm.refunds
                          .where(
                            (r) =>
                                invoicePayments.any((p) => p.id == r.paymentId),
                          )
                          .fold<int>(0, (sum, r) => sum + r.amountMinorUnits);
                      final paid = grossPaid - refunded;
                      final total =
                          invoice.amountMinorUnits - invoice.discountMinorUnits;
                      final balance = total - paid;
                      return Card(
                        color: dark
                            ? const Color(0xFF302B49).withValues(alpha: .84)
                            : Colors.white.withValues(alpha: .82),
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                invoice.invoiceNumber,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                              const SizedBox(height: 5),
                              Text(
                                vm.memberName(invoice.memberId) +
                                    ' • ' +
                                    invoice.status.toUpperCase(),
                              ),
                              Text(
                                'Total: ' +
                                    _money(total) +
                                    '  |  Paid: ' +
                                    _money(paid),
                              ),
                              Text(
                                'Balance: ' + _money(balance),
                                style: TextStyle(
                                  fontWeight: FontWeight.w900,
                                  color: balance > 0
                                      ? const Color(0xFFB66A35)
                                      : const Color(0xFF3C9C77),
                                ),
                              ),
                              Align(
                                alignment: Alignment.centerRight,
                                child: Wrap(
                                  spacing: 8,
                                  children: [
                                    OutlinedButton.icon(
                                      onPressed: () async {
                                        try {
                                          await FinanceDocumentService(
                                            locator<AppDatabase>(),
                                          ).printInvoice(invoice);
                                        } catch (error) {
                                          if (context.mounted) {
                                            ScaffoldMessenger.of(
                                              context,
                                            ).showSnackBar(
                                              SnackBar(
                                                content: Text(
                                                  'Could not prepare invoice: ' +
                                                      error.toString(),
                                                ),
                                              ),
                                            );
                                          }
                                        }
                                      },
                                      icon: const Icon(
                                        Icons.picture_as_pdf_rounded,
                                      ),
                                      label: const Text('Print invoice'),
                                    ),
                                    if (balance > 0)
                                      FilledButton.tonalIcon(
                                        onPressed: () => _recordPayment(
                                          context,
                                          vm,
                                          invoice.id,
                                          balance,
                                        ),
                                        icon: const Icon(
                                          Icons.payments_rounded,
                                        ),
                                        label: const Text('Record payment'),
                                      ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    }),
                    const SizedBox(height: 18),
                    _heading(context, 'PAYMENT RECEIPTS'),
                    if (vm.payments.isEmpty)
                      const _EmptyPanel('No payments recorded yet.'),
                    ...vm.payments.map(
                      (p) => Card(
                        color: dark
                            ? const Color(0xFF302B49).withValues(alpha: .84)
                            : Colors.white.withValues(alpha: .82),
                        child: ListTile(
                          leading: const Icon(
                            Icons.receipt_long_rounded,
                            color: Color(0xFF3C9C77),
                          ),
                          title: Text(
                            p.receiptNumber ?? 'Payment #' + p.id.toString(),
                            style: const TextStyle(fontWeight: FontWeight.w800),
                          ),
                          subtitle: Text(
                            vm.memberName(p.memberId) +
                                ' • ' +
                                p.paymentMethod +
                                ' • ' +
                                _date(p.paidAt),
                          ),
                          trailing: PopupMenuButton<String>(
                            onSelected: (action) async {
                              if (action == 'receipt') {
                                try {
                                  await FinanceDocumentService(
                                    locator<AppDatabase>(),
                                  ).printReceipt(p);
                                } catch (error) {
                                  if (context.mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text(
                                          'Could not prepare receipt: ' +
                                              error.toString(),
                                        ),
                                      ),
                                    );
                                  }
                                }
                              } else if (action == 'refund') {
                                try {
                                  final refundable = await vm.refundableBalance(
                                    p.id,
                                  );
                                  if (refundable > 0 && context.mounted) {
                                    await _recordRefund(
                                      context,
                                      vm,
                                      p.id,
                                      refundable,
                                    );
                                  }
                                } catch (error) {
                                  if (context.mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text(
                                          'Could not start refund: ' +
                                              error.toString(),
                                        ),
                                      ),
                                    );
                                  }
                                }
                              }
                            },
                            itemBuilder: (_) => [
                              const PopupMenuItem(
                                value: 'receipt',
                                child: Text('Print receipt'),
                              ),
                              if (p.status == 'completed')
                                const PopupMenuItem(
                                  value: 'refund',
                                  child: Text('Refund payment'),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 18),
                    _heading(context, 'REFUND HISTORY'),
                    if (vm.refunds.isEmpty)
                      const _EmptyPanel('No refunds recorded yet.'),
                    ...vm.refunds.map((refund) {
                      final payment = vm.payments.where(
                        (item) => item.id == refund.paymentId,
                      );
                      final receipt = payment.isEmpty
                          ? 'Payment #${refund.paymentId}'
                          : (payment.first.receiptNumber ??
                                'Payment #${refund.paymentId}');
                      return Card(
                        color: dark
                            ? const Color(0xFF302B49).withValues(alpha: .84)
                            : Colors.white.withValues(alpha: .82),
                        child: ListTile(
                          leading: const Icon(
                            Icons.currency_exchange_rounded,
                            color: Color(0xFFB66A35),
                          ),
                          title: Text(
                            receipt,
                            style: const TextStyle(fontWeight: FontWeight.w800),
                          ),
                          subtitle: Text(
                            refund.reason + ' • ' + _date(refund.processedAt),
                          ),
                          trailing: Text(
                            '- ' + _money(refund.amountMinorUnits),
                          ),
                        ),
                      );
                    }),
                  ],
                ),
        ),
      ),
    );
  }

  Future<void> _newSubscription(
    BuildContext context,
    FinanceViewModel vm,
  ) async {
    int? memberId = vm.members.first.id;
    int? planId = vm.plans.first.id;
    final discount = TextEditingController(text: '0');
    DateTime start = DateTime.now();
    final form = GlobalKey<FormState>();
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          title: const Text('Create subscription'),
          content: SizedBox(
            width: 420,
            child: Form(
              key: form,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  DropdownButtonFormField<int>(
                    initialValue: memberId,
                    decoration: const InputDecoration(labelText: 'Member'),
                    items: vm.members
                        .map(
                          (m) => DropdownMenuItem(
                            value: m.id,
                            child: Text(m.fullName),
                          ),
                        )
                        .toList(),
                    onChanged: (v) => setState(() => memberId = v),
                  ),
                  DropdownButtonFormField<int>(
                    initialValue: planId,
                    decoration: const InputDecoration(labelText: 'Plan'),
                    items: vm.plans
                        .map(
                          (p) => DropdownMenuItem(
                            value: p.id,
                            child: Text(
                              p.name + ' • ' + _money(p.priceMinorUnits),
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (v) => setState(() => planId = v),
                  ),
                  TextFormField(
                    controller: discount,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: const InputDecoration(
                      labelText: 'Discount (PKR)',
                    ),
                    validator: (v) {
                      final n = double.tryParse(v ?? '');
                      return n == null || n < 0
                          ? 'Enter a valid discount'
                          : null;
                    },
                  ),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Start date'),
                    subtitle: Text(_date(start)),
                    trailing: IconButton(
                      icon: const Icon(Icons.calendar_month_rounded),
                      onPressed: () async {
                        final picked = await showDatePicker(
                          context: context,
                          initialDate: start,
                          firstDate: DateTime(2000),
                          lastDate: DateTime(2100),
                        );
                        if (picked != null) setState(() => start = picked);
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                if (form.currentState!.validate())
                  Navigator.pop(dialogContext, true);
              },
              child: const Text('Create'),
            ),
          ],
        ),
      ),
    );
    if (saved == true && memberId != null && planId != null) {
      try {
        final discountMinor = (double.parse(discount.text) * 100).round();
        final plan = vm.plans.firstWhere((p) => p.id == planId);
        if (discountMinor > plan.priceMinorUnits)
          throw ArgumentError('Discount cannot exceed plan price.');
        await vm.createSubscription(
          memberId: memberId!,
          planId: planId!,
          startDate: start,
          discountMinorUnits: discountMinor,
        );
      } catch (error) {
        if (context.mounted)
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Could not create subscription: ' + error.toString(),
              ),
            ),
          );
      }
    }
    discount.dispose();
  }

  Future<void> _recordRefund(
    BuildContext context,
    FinanceViewModel vm,
    int paymentId,
    int refundable,
  ) async {
    final amount = TextEditingController(
      text: (refundable / 100).toStringAsFixed(2),
    );
    final reason = TextEditingController();
    final form = GlobalKey<FormState>();
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Refund payment'),
        content: SizedBox(
          width: 400,
          child: Form(
            key: form,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('Remaining refundable amount: ' + _money(refundable)),
                TextFormField(
                  controller: amount,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: const InputDecoration(
                    labelText: 'Refund amount (PKR)',
                  ),
                  validator: (value) {
                    final parsed = double.tryParse(value ?? '');
                    if (parsed == null || parsed <= 0)
                      return 'Enter a positive amount';
                    if ((parsed * 100).round() > refundable)
                      return 'Exceeds refundable amount';
                    return null;
                  },
                ),
                TextFormField(
                  controller: reason,
                  decoration: const InputDecoration(
                    labelText: 'Reason for refund',
                  ),
                  validator: (value) => value == null || value.trim().isEmpty
                      ? 'Refund reason is required'
                      : null,
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              if (form.currentState!.validate())
                Navigator.pop(dialogContext, true);
            },
            child: const Text('Confirm refund'),
          ),
        ],
      ),
    );
    if (saved == true) {
      try {
        await vm.recordRefund(
          paymentId: paymentId,
          amountMinorUnits: (double.parse(amount.text) * 100).round(),
          reason: reason.text,
        );
      } catch (error) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Could not record refund: ' + error.toString()),
            ),
          );
        }
      }
    }
    amount.dispose();
    reason.dispose();
  }

  Future<void> _recordPayment(
    BuildContext context,
    FinanceViewModel vm,
    int invoiceId,
    int balance,
  ) async {
    final amount = TextEditingController(
      text: (balance / 100).toStringAsFixed(2),
    );
    final reference = TextEditingController();
    String method = 'cash';
    final form = GlobalKey<FormState>();
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          title: const Text('Record payment'),
          content: SizedBox(
            width: 400,
            child: Form(
              key: form,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextFormField(
                    controller: amount,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: const InputDecoration(
                      labelText: 'Amount (PKR)',
                    ),
                    validator: (v) {
                      final n = double.tryParse(v ?? '');
                      if (n == null || n <= 0) return 'Enter a positive amount';
                      if ((n * 100).round() > balance)
                        return 'Exceeds remaining balance';
                      return null;
                    },
                  ),
                  DropdownButtonFormField<String>(
                    initialValue: method,
                    decoration: const InputDecoration(
                      labelText: 'Payment method',
                    ),
                    items: const [
                      DropdownMenuItem(value: 'cash', child: Text('Cash')),
                      DropdownMenuItem(value: 'card', child: Text('Card')),
                      DropdownMenuItem(
                        value: 'bank_transfer',
                        child: Text('Bank transfer'),
                      ),
                      DropdownMenuItem(value: 'online', child: Text('Online')),
                      DropdownMenuItem(value: 'other', child: Text('Other')),
                    ],
                    onChanged: (v) => setState(() => method = v ?? 'cash'),
                  ),
                  TextFormField(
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
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                if (form.currentState!.validate())
                  Navigator.pop(dialogContext, true);
              },
              child: const Text('Save payment'),
            ),
          ],
        ),
      ),
    );
    if (saved == true) {
      try {
        await vm.recordPayment(
          invoiceId: invoiceId,
          amountMinorUnits: (double.parse(amount.text) * 100).round(),
          paymentMethod: method,
          reference: reference.text,
        );
      } catch (error) {
        if (context.mounted)
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Could not record payment: ' + error.toString()),
            ),
          );
      }
    }
    amount.dispose();
    reference.dispose();
  }

  @override
  FinanceViewModel viewModelBuilder(BuildContext context) => FinanceViewModel();
  @override
  void onViewModelReady(FinanceViewModel viewModel) {
    viewModel.initialise();
    super.onViewModelReady(viewModel);
  }
}

Widget _heading(BuildContext context, String text) => Padding(
  padding: const EdgeInsets.fromLTRB(4, 8, 4, 10),
  child: Text(
    text,
    style: Theme.of(context).textTheme.labelLarge?.copyWith(
      fontWeight: FontWeight.w900,
      letterSpacing: 1.1,
    ),
  ),
);

class _EmptyPanel extends StatelessWidget {
  const _EmptyPanel(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Card(
    color: Colors.white.withValues(alpha: .60),
    child: Padding(
      padding: const EdgeInsets.all(18),
      child: Text(text, textAlign: TextAlign.center),
    ),
  );
}

Widget _collectionSummary(FinanceViewModel vm) {
  final now = DateTime.now();
  final monthPayments = vm.payments.where(
    (payment) =>
        payment.status == 'completed' &&
        payment.paidAt.year == now.year &&
        payment.paidAt.month == now.month,
  );
  final monthRefunds = vm.refunds.where(
    (refund) =>
        refund.processedAt.year == now.year &&
        refund.processedAt.month == now.month,
  );
  final collected = monthPayments.fold<int>(
    0,
    (sum, payment) => sum + payment.amountMinorUnits,
  );
  final refunded = monthRefunds.fold<int>(
    0,
    (sum, refund) => sum + refund.amountMinorUnits,
  );
  var outstanding = 0;
  for (final invoice in vm.invoices) {
    final invoicePayments = vm.payments.where(
      (payment) =>
          payment.invoiceId == invoice.id && payment.status == 'completed',
    );
    final gross = invoicePayments.fold<int>(
      0,
      (sum, payment) => sum + payment.amountMinorUnits,
    );
    final refundTotal = vm.refunds
        .where(
          (refund) =>
              invoicePayments.any((payment) => payment.id == refund.paymentId),
        )
        .fold<int>(0, (sum, refund) => sum + refund.amountMinorUnits);
    final due =
        invoice.amountMinorUnits -
        invoice.discountMinorUnits -
        gross +
        refundTotal;
    if (due > 0) outstanding += due;
  }
  final net = collected - refunded;
  return Card(
    color: Colors.white.withValues(alpha: .78),
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          _summaryLine('This month collected', _money(collected)),
          _summaryLine('This month refunded', _money(refunded)),
          const Divider(height: 18),
          _summaryLine('Net collections this month', _money(net), strong: true),
          _summaryLine(
            'Outstanding invoices',
            _money(outstanding),
            strong: true,
          ),
        ],
      ),
    ),
  );
}

Widget _summaryLine(String label, String value, {bool strong = false}) =>
    Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                fontWeight: strong ? FontWeight.w800 : FontWeight.w500,
              ),
            ),
          ),
          Text(value, style: TextStyle(fontWeight: FontWeight.w900)),
        ],
      ),
    );

class _CollectionReport extends StatefulWidget {
  const _CollectionReport({required this.vm});
  final FinanceViewModel vm;

  @override
  State<_CollectionReport> createState() => _CollectionReportState();
}

class _CollectionReportState extends State<_CollectionReport> {
  late DateTimeRange _range;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _range = DateTimeRange(
      start: DateTime(now.year, now.month, 1),
      end: DateTime(now.year, now.month + 1, 0),
    );
  }

  Future<void> _chooseRange() async {
    final selected = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
      initialDateRange: _range,
    );
    if (selected != null) setState(() => _range = selected);
  }

  bool _within(DateTime date) {
    final day = DateTime(date.year, date.month, date.day);
    return !day.isBefore(
          DateTime(_range.start.year, _range.start.month, _range.start.day),
        ) &&
        !day.isAfter(
          DateTime(_range.end.year, _range.end.month, _range.end.day),
        );
  }

  @override
  Widget build(BuildContext context) {
    final payments = widget.vm.payments
        .where((p) => p.status == 'completed' && _within(p.paidAt))
        .toList();
    final refunds = widget.vm.refunds
        .where((r) => _within(r.processedAt))
        .toList();
    final gross = payments.fold<int>(0, (sum, p) => sum + p.amountMinorUnits);
    final refunded = refunds.fold<int>(0, (sum, r) => sum + r.amountMinorUnits);
    final methods = <String, int>{};
    for (final payment in payments) {
      methods.update(
        payment.paymentMethod,
        (amount) => amount + payment.amountMinorUnits,
        ifAbsent: () => payment.amountMinorUnits,
      );
    }
    final orderedMethods = methods.entries.toList()
      ..sort((a, b) => a.key.compareTo(b.key));
    return Card(
      color: Colors.white.withValues(alpha: .78),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  _date(_range.start) + ' – ' + _date(_range.end),
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                TextButton.icon(
                  onPressed: _chooseRange,
                  icon: const Icon(Icons.date_range_rounded),
                  label: const Text('Choose dates'),
                ),
              ],
            ),
            const Divider(),
            _summaryLine('Gross collections', _money(gross)),
            _summaryLine('Refunds processed', _money(refunded)),
            _summaryLine(
              'Net collections',
              _money(gross - refunded),
              strong: true,
            ),
            if (orderedMethods.isNotEmpty) ...[
              const Divider(),
              const Text(
                'COLLECTION BY PAYMENT METHOD',
                style: TextStyle(
                  fontWeight: FontWeight.w900,
                  letterSpacing: .6,
                ),
              ),
              const SizedBox(height: 6),
              ...orderedMethods.map(
                (entry) => _summaryLine(
                  entry.key.replaceAll('_', ' ').toUpperCase(),
                  _money(entry.value),
                ),
              ),
            ],
            if (payments.isEmpty && refunds.isEmpty)
              const Padding(
                padding: EdgeInsets.only(top: 8),
                child: Text('No collections or refunds in this date range.'),
              ),
          ],
        ),
      ),
    );
  }
}

String _money(int minor) => 'PKR ' + (minor / 100).toStringAsFixed(2);
String _date(DateTime value) =>
    value.day.toString().padLeft(2, '0') +
    '/' +
    value.month.toString().padLeft(2, '0') +
    '/' +
    value.year.toString();
