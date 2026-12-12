import 'package:flutter/material.dart';
import 'package:gym_management_flutter/app/app.locator.dart';
import 'package:gym_management_flutter/auth/auth_session_service.dart';
import 'package:gym_management_flutter/auth/role_permissions.dart';
import 'package:gym_management_flutter/database/app_database.dart';
import 'package:stacked/stacked.dart';

import '../../common/preference_tab_bar.dart';
import 'staff_viewmodel.dart';

List<Widget> _withDialogFieldSpacing(List<Widget> fields) {
  final spaced = <Widget>[];
  for (var index = 0; index < fields.length; index++) {
    if (index > 0) spaced.add(const SizedBox(height: 12));
    spaced.add(fields[index]);
  }
  return spaced;
}

class StaffView extends StackedView<StaffViewModel> {
  const StaffView({super.key});

  @override
  Widget builder(BuildContext context, StaffViewModel vm, Widget? child) {
    if (!locator<AuthSessionService>().can(AppPermission.manageStaff)) {
      return const Scaffold(
        body: Center(
          child: Text('You do not have permission to manage staff.'),
        ),
      );
    }
    return DefaultTabController(
      length: 3,
      child: Builder(
        builder: (context) {
          final tabs = DefaultTabController.of(context);
          return Scaffold(
            appBar: AppBar(
              title: const Text('Trainers & Staff'),
              bottom: const PreferenceTabBar(
                tabs: [
                  PreferenceTab(label: 'Profiles', icon: Icons.groups_rounded),
                  PreferenceTab(
                    label: 'Schedule',
                    icon: Icons.calendar_month_rounded,
                  ),
                  PreferenceTab(label: 'Salary', icon: Icons.payments_rounded),
                ],
              ),
            ),
            floatingActionButton: FloatingActionButton.extended(
              onPressed: vm.isBusy
                  ? null
                  : () {
                      if (tabs.index == 0) {
                        _showStaffForm(context, vm);
                      } else if (tabs.index == 1) {
                        _showScheduleForm(context, vm);
                      } else {
                        _showSalaryForm(context, vm);
                      }
                    },
              icon: const Icon(Icons.add_rounded),
              label: const Text('Add item'),
            ),
            body: Column(
              children: [
                if (vm.errorMessage != null)
                  MaterialBanner(
                    content: Text(vm.errorMessage!),
                    actions: [
                      TextButton(
                        onPressed: vm.initialise,
                        child: const Text('Retry'),
                      ),
                    ],
                  ),
                if (vm.successMessage != null)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        vm.successMessage!,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.primary,
                        ),
                      ),
                    ),
                  ),
                Expanded(
                  child:
                      vm.isBusy &&
                          vm.staff.isEmpty &&
                          vm.schedules.isEmpty &&
                          vm.salaryPayments.isEmpty
                      ? const Center(child: CircularProgressIndicator())
                      : TabBarView(
                          children: [
                            _profiles(context, vm),
                            _schedules(context, vm),
                            _salary(context, vm),
                          ],
                        ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _profiles(BuildContext context, StaffViewModel vm) {
    if (vm.staff.isEmpty)
      return const _EmptyState('No trainers or staff profiles yet.');
    return RefreshIndicator(
      onRefresh: vm.initialise,
      child: ListView.builder(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 88),
        itemCount: vm.staff.length,
        itemBuilder: (context, index) {
          final person = vm.staff[index];
          return Card(
            child: ListTile(
              leading: CircleAvatar(
                child: Icon(
                  person.staffType == 'trainer'
                      ? Icons.fitness_center_rounded
                      : Icons.badge_rounded,
                ),
              ),
              title: Text(person.fullName),
              subtitle: Text(
                person.designation +
                    ' • ' +
                    person.phone +
                    '\n' +
                    (person.staffType == 'trainer' ? 'Trainer' : 'Staff') +
                    ' • PKR ' +
                    (person.monthlySalaryMinorUnits / 100).toStringAsFixed(2) +
                    ' / month • ' +
                    person.status,
              ),
              isThreeLine: true,
              trailing: PopupMenuButton<String>(
                onSelected: (value) {
                  if (value == 'edit') {
                    _showStaffForm(context, vm, profile: person);
                  } else {
                    vm.setStaffStatus(person.id, value);
                  }
                },
                itemBuilder: (_) => [
                  const PopupMenuItem(
                    value: 'edit',
                    child: Text('Edit profile'),
                  ),
                  PopupMenuItem(
                    value: person.status == 'active' ? 'inactive' : 'active',
                    child: Text(
                      person.status == 'active' ? 'Deactivate' : 'Activate',
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _schedules(BuildContext context, StaffViewModel vm) {
    return RefreshIndicator(
      onRefresh: vm.initialise,
      child: ListView.builder(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 88),
        itemCount: vm.schedules.length + 2,
        itemBuilder: (context, index) {
          if (index == 0) {
            return _dateFilterControls(
              context,
              from: vm.scheduleFrom,
              to: vm.scheduleTo,
              onSelected: (range) =>
                  vm.filterSchedules(from: range?.start, to: range?.end),
              onClear: () => vm.filterSchedules(),
            );
          }
          if (index == 1)
            return vm.schedules.isEmpty
                ? const _EmptyState('No shifts found for this date range.')
                : const SizedBox.shrink();
          final shift = vm.schedules[index - 2];
          final matches = vm.staff.where((item) => item.id == shift.staffId);
          final personName = matches.isEmpty
              ? 'Staff #' + shift.staffId.toString()
              : matches.first.fullName;
          return Card(
            child: ListTile(
              leading: const CircleAvatar(
                child: Icon(Icons.event_available_rounded),
              ),
              title: Text(shift.title),
              subtitle: Text(
                personName +
                    '\n' +
                    _dateTime(shift.startAt) +
                    ' – ' +
                    _dateTime(shift.endAt),
              ),
              isThreeLine: true,
              trailing: PopupMenuButton<String>(
                onSelected: (value) {
                  if (value == 'edit') {
                    _showScheduleForm(context, vm, shift: shift);
                  } else {
                    vm.setScheduleStatus(shift.id, value);
                  }
                },
                itemBuilder: (_) => [
                  const PopupMenuItem(value: 'edit', child: Text('Edit shift')),
                  if (shift.status == 'scheduled')
                    const PopupMenuItem(
                      value: 'completed',
                      child: Text('Mark completed'),
                    ),
                  if (shift.status == 'scheduled')
                    const PopupMenuItem(
                      value: 'cancelled',
                      child: Text('Cancel shift'),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _salary(BuildContext context, StaffViewModel vm) {
    final totalPaid = vm.salaryPayments.fold<int>(
      0,
      (total, payment) => total + payment.amountMinorUnits,
    );
    final monthlyPayroll = vm.staff
        .where((person) => person.status == 'active')
        .fold<int>(
          0,
          (total, person) => total + person.monthlySalaryMinorUnits,
        );
    return RefreshIndicator(
      onRefresh: vm.initialise,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 88),
        children: [
          _dateFilterControls(
            context,
            from: vm.salaryFrom,
            to: vm.salaryTo,
            onSelected: (range) =>
                vm.filterSalaryPayments(from: range?.start, to: range?.end),
            onClear: () => vm.filterSalaryPayments(),
          ),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Salary overview',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: _SalaryMetric(
                          label: 'Total paid',
                          value: 'PKR ' + (totalPaid / 100).toStringAsFixed(2),
                          icon: Icons.payments_rounded,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _SalaryMetric(
                          label: 'Active monthly payroll',
                          value:
                              'PKR ' +
                              (monthlyPayroll / 100).toStringAsFixed(2),
                          icon: Icons.account_balance_wallet_rounded,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'Recorded payments: ' + vm.salaryPayments.length.toString(),
                  ),
                ],
              ),
            ),
          ),
          if (vm.salaryPayments.isEmpty)
            const Padding(
              padding: EdgeInsets.only(top: 28),
              child: _EmptyState('No salary payments recorded yet.'),
            )
          else
            ...vm.salaryPayments.map((payment) {
              final matches = vm.staff.where(
                (item) => item.id == payment.staffId,
              );
              final personName = matches.isEmpty
                  ? 'Staff #' + payment.staffId.toString()
                  : matches.first.fullName;
              return Card(
                child: ListTile(
                  leading: const CircleAvatar(
                    child: Icon(Icons.account_balance_wallet_rounded),
                  ),
                  title: Text(personName),
                  subtitle: Text(
                    'Period: ' +
                        _date(payment.periodStart) +
                        ' – ' +
                        _date(payment.periodEnd) +
                        '\nPaid: ' +
                        _date(payment.paidAt) +
                        ' • ' +
                        payment.paymentMethod,
                  ),
                  isThreeLine: true,
                  trailing: Text(
                    'PKR ' +
                        (payment.amountMinorUnits / 100).toStringAsFixed(2),
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
              );
            }),
        ],
      ),
    );
  }

  Widget _dateFilterControls(
    BuildContext context, {
    required DateTime? from,
    required DateTime? to,
    required ValueChanged<DateTimeRange?> onSelected,
    required VoidCallback onClear,
  }) {
    final hasRange = from != null && to != null;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Expanded(
            child: OutlinedButton.icon(
              onPressed: () async {
                final picked = await showDateRangePicker(
                  context: context,
                  firstDate: DateTime(2000),
                  lastDate: DateTime(2100),
                  initialDateRange: hasRange
                      ? DateTimeRange(start: from, end: to)
                      : null,
                );
                if (picked != null) onSelected(picked);
              },
              icon: const Icon(Icons.filter_alt_rounded),
              label: Text(
                hasRange
                    ? _date(from) + ' – ' + _date(to)
                    : 'Filter by date range',
              ),
            ),
          ),
          if (hasRange) ...[
            const SizedBox(width: 8),
            IconButton(
              tooltip: 'Clear date filter',
              onPressed: onClear,
              icon: const Icon(Icons.clear_rounded),
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _showStaffForm(
    BuildContext context,
    StaffViewModel vm, {
    StaffProfile? profile,
  }) async {
    final name = TextEditingController(text: profile?.fullName ?? '');
    final designation = TextEditingController(text: profile?.designation ?? '');
    final phone = TextEditingController(text: profile?.phone ?? '');
    final email = TextEditingController(text: profile?.email ?? '');
    final salary = TextEditingController(
      text: profile == null
          ? ''
          : (profile.monthlySalaryMinorUnits / 100).toStringAsFixed(2),
    );
    final notes = TextEditingController(text: profile?.notes ?? '');
    var type = profile?.staffType ?? 'trainer';
    var joiningDate = profile?.joiningDate ?? DateTime.now();
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          title: Text(profile == null ? 'Add trainer / staff' : 'Edit profile'),
          content: SingleChildScrollView(
            child: SizedBox(
              width: 420,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: name,
                    decoration: const InputDecoration(labelText: 'Full name *'),
                  ),
                  DropdownButtonFormField<String>(
                    value: type,
                    decoration: const InputDecoration(
                      labelText: 'Profile type',
                    ),
                    items: const [
                      DropdownMenuItem(
                        value: 'trainer',
                        child: Text('Trainer'),
                      ),
                      DropdownMenuItem(value: 'staff', child: Text('Staff')),
                    ],
                    onChanged: (value) =>
                        setState(() => type = value ?? 'trainer'),
                  ),
                  TextField(
                    controller: designation,
                    decoration: const InputDecoration(
                      labelText: 'Designation *',
                    ),
                  ),
                  TextField(
                    controller: phone,
                    keyboardType: TextInputType.phone,
                    decoration: const InputDecoration(labelText: 'Phone *'),
                  ),
                  TextField(
                    controller: email,
                    keyboardType: TextInputType.emailAddress,
                    decoration: const InputDecoration(labelText: 'Email'),
                  ),
                  TextField(
                    controller: salary,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: const InputDecoration(
                      labelText: 'Monthly salary (PKR)',
                    ),
                  ),
                  TextField(
                    controller: notes,
                    maxLines: 2,
                    decoration: const InputDecoration(labelText: 'Notes'),
                  ),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      onPressed: () async {
                        final picked = await showDatePicker(
                          context: context,
                          initialDate: joiningDate,
                          firstDate: DateTime(2000),
                          lastDate: DateTime.now(),
                        );
                        if (picked != null)
                          setState(() => joiningDate = picked);
                      },
                      icon: const Icon(Icons.date_range_rounded),
                      label: Text('Joined: ' + _date(joiningDate)),
                    ),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () async {
                final parsed = double.tryParse(
                  salary.text.trim().isEmpty ? '0' : salary.text.trim(),
                );
                if (name.text.trim().isEmpty ||
                    designation.text.trim().isEmpty ||
                    phone.text.trim().isEmpty ||
                    parsed == null ||
                    parsed < 0)
                  return;
                try {
                  if (profile == null) {
                    await vm.addStaff(
                      fullName: name.text,
                      staffType: type,
                      designation: designation.text,
                      phone: phone.text,
                      email: email.text,
                      monthlySalaryMinorUnits: (parsed * 100).round(),
                      joiningDate: joiningDate,
                      notes: notes.text,
                    );
                  } else {
                    await vm.updateStaff(
                      profile: profile,
                      fullName: name.text,
                      staffType: type,
                      designation: designation.text,
                      phone: phone.text,
                      email: email.text,
                      monthlySalaryMinorUnits: (parsed * 100).round(),
                      joiningDate: joiningDate,
                      notes: notes.text,
                    );
                  }
                  if (dialogContext.mounted) Navigator.pop(dialogContext);
                } catch (error) {
                  if (dialogContext.mounted)
                    ScaffoldMessenger.of(
                      dialogContext,
                    ).showSnackBar(SnackBar(content: Text(error.toString())));
                }
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
    name.dispose();
    designation.dispose();
    phone.dispose();
    email.dispose();
    salary.dispose();
    notes.dispose();
  }

  Future<void> _showScheduleForm(
    BuildContext context,
    StaffViewModel vm, {
    StaffSchedule? shift,
  }) async {
    final active = vm.staff
        .where((person) => person.status == 'active')
        .toList();
    if (active.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Add an active staff profile first.')),
      );
      return;
    }
    final title = TextEditingController(
      text: shift?.title ?? 'Training session',
    );
    final notes = TextEditingController(text: shift?.notes ?? '');
    var staffId = shift?.staffId ?? active.first.id;
    var start = shift?.startAt ?? DateTime.now().add(const Duration(hours: 1));
    var end = shift?.endAt ?? start.add(const Duration(hours: 1));
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          title: Text(shift == null ? 'Schedule a shift' : 'Edit shift'),
          content: SizedBox(
            width: 420,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: _withDialogFieldSpacing([
                  DropdownButtonFormField<int>(
                    value: staffId,
                    decoration: const InputDecoration(
                      labelText: 'Trainer / staff',
                    ),
                    items: active
                        .map(
                          (person) => DropdownMenuItem(
                            value: person.id,
                            child: Text(
                              person.fullName + ' — ' + person.designation,
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (value) =>
                        setState(() => staffId = value ?? staffId),
                  ),
                  TextField(
                    controller: title,
                    decoration: const InputDecoration(labelText: 'Shift title'),
                  ),
                  TextField(
                    controller: notes,
                    decoration: const InputDecoration(labelText: 'Notes'),
                  ),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Starts'),
                    subtitle: Text(_dateTime(start)),
                    trailing: const Icon(Icons.edit_calendar_rounded),
                    onTap: () async {
                      final date = await showDatePicker(
                        context: context,
                        initialDate: start,
                        firstDate: DateTime.now().subtract(
                          const Duration(days: 365),
                        ),
                        lastDate: DateTime.now().add(const Duration(days: 730)),
                      );
                      if (date == null || !context.mounted) return;
                      final time = await showTimePicker(
                        context: context,
                        initialTime: TimeOfDay.fromDateTime(start),
                      );
                      if (time != null)
                        setState(
                          () => start = DateTime(
                            date.year,
                            date.month,
                            date.day,
                            time.hour,
                            time.minute,
                          ),
                        );
                    },
                  ),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Ends'),
                    subtitle: Text(_dateTime(end)),
                    trailing: const Icon(Icons.edit_calendar_rounded),
                    onTap: () async {
                      final date = await showDatePicker(
                        context: context,
                        initialDate: end,
                        firstDate: DateTime.now().subtract(
                          const Duration(days: 365),
                        ),
                        lastDate: DateTime.now().add(const Duration(days: 730)),
                      );
                      if (date == null || !context.mounted) return;
                      final time = await showTimePicker(
                        context: context,
                        initialTime: TimeOfDay.fromDateTime(end),
                      );
                      if (time != null)
                        setState(
                          () => end = DateTime(
                            date.year,
                            date.month,
                            date.day,
                            time.hour,
                            time.minute,
                          ),
                        );
                    },
                  ),
                ]),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () async {
                try {
                  if (shift == null) {
                    await vm.addSchedule(
                      staffId: staffId,
                      title: title.text,
                      startAt: start,
                      endAt: end,
                      notes: notes.text,
                    );
                  } else {
                    await vm.updateSchedule(
                      schedule: shift,
                      staffId: staffId,
                      title: title.text,
                      startAt: start,
                      endAt: end,
                      notes: notes.text,
                    );
                  }
                  if (dialogContext.mounted) Navigator.pop(dialogContext);
                } catch (error) {
                  if (dialogContext.mounted)
                    ScaffoldMessenger.of(
                      dialogContext,
                    ).showSnackBar(SnackBar(content: Text(error.toString())));
                }
              },
              child: Text(shift == null ? 'Schedule' : 'Save changes'),
            ),
          ],
        ),
      ),
    );
    title.dispose();
    notes.dispose();
  }

  Future<void> _showSalaryForm(BuildContext context, StaffViewModel vm) async {
    final active = vm.staff
        .where((person) => person.status == 'active')
        .toList();
    if (active.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Add an active staff profile first.')),
      );
      return;
    }
    final amount = TextEditingController();
    final reference = TextEditingController();
    final notes = TextEditingController();
    var staffId = active.first.id;
    final now = DateTime.now();
    var periodStart = DateTime(now.year, now.month, 1);
    var periodEnd = DateTime(now.year, now.month + 1, 0);
    var method = 'cash';
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          title: const Text('Record salary payment'),
          content: SizedBox(
            width: 420,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  DropdownButtonFormField<int>(
                    value: staffId,
                    decoration: const InputDecoration(
                      labelText: 'Trainer / staff',
                    ),
                    items: active
                        .map(
                          (person) => DropdownMenuItem(
                            value: person.id,
                            child: Text(person.fullName),
                          ),
                        )
                        .toList(),
                    onChanged: (value) =>
                        setState(() => staffId = value ?? staffId),
                  ),
                  TextField(
                    controller: amount,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: const InputDecoration(
                      labelText: 'Amount paid (PKR)',
                    ),
                  ),
                  DropdownButtonFormField<String>(
                    value: method,
                    decoration: const InputDecoration(
                      labelText: 'Payment method',
                    ),
                    items: const [
                      DropdownMenuItem(value: 'cash', child: Text('Cash')),
                      DropdownMenuItem(
                        value: 'bank',
                        child: Text('Bank transfer'),
                      ),
                      DropdownMenuItem(value: 'card', child: Text('Card')),
                      DropdownMenuItem(value: 'other', child: Text('Other')),
                    ],
                    onChanged: (value) =>
                        setState(() => method = value ?? 'cash'),
                  ),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Salary period'),
                    subtitle: Text(
                      _date(periodStart) + ' – ' + _date(periodEnd),
                    ),
                    trailing: const Icon(Icons.date_range_rounded),
                    onTap: () async {
                      final picked = await showDateRangePicker(
                        context: context,
                        firstDate: DateTime(2000),
                        lastDate: DateTime.now().add(const Duration(days: 730)),
                        initialDateRange: DateTimeRange(
                          start: periodStart,
                          end: periodEnd,
                        ),
                      );
                      if (picked != null)
                        setState(() {
                          periodStart = picked.start;
                          periodEnd = picked.end;
                        });
                    },
                  ),
                  TextField(
                    controller: reference,
                    decoration: const InputDecoration(
                      labelText: 'Reference (optional)',
                    ),
                  ),
                  TextField(
                    controller: notes,
                    decoration: const InputDecoration(labelText: 'Notes'),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () async {
                final parsed = double.tryParse(amount.text.trim());
                if (parsed == null || parsed <= 0) return;
                try {
                  await vm.addSalaryPayment(
                    staffId: staffId,
                    periodStart: periodStart,
                    periodEnd: periodEnd,
                    amountMinorUnits: (parsed * 100).round(),
                    paymentMethod: method,
                    reference: reference.text,
                    notes: notes.text,
                  );
                  if (dialogContext.mounted) Navigator.pop(dialogContext);
                } catch (error) {
                  if (dialogContext.mounted)
                    ScaffoldMessenger.of(
                      dialogContext,
                    ).showSnackBar(SnackBar(content: Text(error.toString())));
                }
              },
              child: const Text('Save payment'),
            ),
          ],
        ),
      ),
    );
    amount.dispose();
    reference.dispose();
    notes.dispose();
  }

  @override
  StaffViewModel viewModelBuilder(BuildContext context) => StaffViewModel();

  @override
  void onViewModelReady(StaffViewModel viewModel) {
    viewModel.initialise();
    super.onViewModelReady(viewModel);
  }
}

class _SalaryMetric extends StatelessWidget {
  const _SalaryMetric({
    required this.label,
    required this.value,
    required this.icon,
  });

  final String label;
  final String value;
  final IconData icon;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Icon(icon, color: Theme.of(context).colorScheme.primary),
      const SizedBox(height: 6),
      Text(
        value,
        style: Theme.of(
          context,
        ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800),
      ),
      Text(label, style: Theme.of(context).textTheme.bodySmall),
    ],
  );
}

class _EmptyState extends StatelessWidget {
  const _EmptyState(this.message);
  final String message;
  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.inbox_rounded, size: 42),
          const SizedBox(height: 10),
          Text(message, textAlign: TextAlign.center),
        ],
      ),
    ),
  );
}

String _date(DateTime value) =>
    value.day.toString().padLeft(2, '0') +
    '/' +
    value.month.toString().padLeft(2, '0') +
    '/' +
    value.year.toString();
String _dateTime(DateTime value) =>
    _date(value) +
    ' ' +
    value.hour.toString().padLeft(2, '0') +
    ':' +
    value.minute.toString().padLeft(2, '0');
