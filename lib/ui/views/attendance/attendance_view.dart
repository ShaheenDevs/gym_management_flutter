import 'package:flutter/material.dart';
import 'package:gym_management_flutter/app/app.locator.dart';
import 'package:gym_management_flutter/database/app_database.dart';
import 'package:stacked/stacked.dart';

import 'attendance_qr_scanner_view.dart';

import 'attendance_viewmodel.dart';

class AttendanceView extends StackedView<AttendanceViewModel> {
  const AttendanceView({super.key});

  @override
  Widget builder(
    BuildContext context,
    AttendanceViewModel viewModel,
    Widget? child,
  ) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Attendance'),
        actions: [
          IconButton(
            tooltip: 'Scan member QR',
            onPressed: viewModel.isBusy
                ? null
                : () async {
                    final code = await Navigator.of(context).push<String>(
                      MaterialPageRoute(
                        builder: (_) => const AttendanceQrScannerView(),
                      ),
                    );
                    if (code != null && context.mounted) {
                      await viewModel.checkInByCode(code);
                    }
                  },
            icon: const Icon(Icons.qr_code_scanner_rounded),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Member check-in',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Select an active member or enter a member ID or code.',
                  ),
                  const SizedBox(height: 12),
                  DropdownMenu<int>(
                    key: ValueKey(viewModel.selectedMemberId),
                    enabled: !viewModel.isBusy,
                    width: MediaQuery.sizeOf(context).width - 72,
                    enableFilter: true,
                    requestFocusOnTap: true,
                    initialSelection: viewModel.selectedMemberId,
                    label: const Text('Search active members'),
                    leadingIcon: const Icon(Icons.search_rounded),
                    dropdownMenuEntries: [
                      for (final member in viewModel.activeMembers)
                        DropdownMenuEntry(
                          value: member.id,
                          label: '${member.fullName} • ${member.memberCode}',
                        ),
                    ],
                    onSelected: viewModel.selectMember,
                  ),
                  const SizedBox(height: 8),
                  FilledButton.icon(
                    onPressed:
                        viewModel.isBusy || viewModel.selectedMemberId == null
                        ? null
                        : viewModel.checkInSelectedMember,
                    icon: const Icon(Icons.person_pin_circle_rounded),
                    label: const Text('Check in selected member'),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    enabled: !viewModel.isBusy,
                    keyboardType: TextInputType.text,
                    decoration: const InputDecoration(
                      labelText: 'Member ID or code',
                      hintText: 'GYM-...',
                      prefixIcon: Icon(Icons.badge_outlined),
                      border: OutlineInputBorder(),
                    ),
                    onChanged: (value) => viewModel.memberCode = value,
                    onSubmitted: viewModel.checkInByCode,
                  ),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    onPressed: viewModel.isBusy
                        ? null
                        : () => viewModel.checkInByCode(viewModel.memberCode),
                    icon: const Icon(Icons.login_rounded),
                    label: const Text('Check in'),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Attendance date filter'),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: viewModel.isBusy
                              ? null
                              : () async {
                                  final date = await showDatePicker(
                                    context: context,
                                    initialDate:
                                        viewModel.fromDate ?? DateTime.now(),
                                    firstDate: DateTime(2000),
                                    lastDate: DateTime.now(),
                                  );
                                  if (date != null) {
                                    await viewModel.setDateRange(
                                      from: date,
                                      to: viewModel.toDate,
                                    );
                                  }
                                },
                          child: Text(
                            viewModel.fromDate == null
                                ? 'From'
                                : '${viewModel.fromDate!.day}/${viewModel.fromDate!.month}/${viewModel.fromDate!.year}',
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton(
                          onPressed: viewModel.isBusy
                              ? null
                              : () async {
                                  final date = await showDatePicker(
                                    context: context,
                                    initialDate:
                                        viewModel.toDate ?? DateTime.now(),
                                    firstDate:
                                        viewModel.fromDate ?? DateTime(2000),
                                    lastDate: DateTime.now(),
                                  );
                                  if (date != null) {
                                    await viewModel.setDateRange(
                                      from: viewModel.fromDate,
                                      to: date,
                                    );
                                  }
                                },
                          child: Text(
                            viewModel.toDate == null
                                ? 'To'
                                : '${viewModel.toDate!.day}/${viewModel.toDate!.month}/${viewModel.toDate!.year}',
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Clear date filters',
                        onPressed:
                            viewModel.isBusy ||
                                (viewModel.fromDate == null &&
                                    viewModel.toDate == null)
                            ? null
                            : () => viewModel.setDateRange(),
                        icon: const Icon(Icons.filter_alt_off_rounded),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  Expanded(
                    child: _AttendanceMetric(
                      label: 'Visits',
                      value: viewModel.records.length.toString(),
                      icon: Icons.groups_rounded,
                    ),
                  ),
                  Expanded(
                    child: _AttendanceMetric(
                      label: 'Inside now',
                      value: viewModel.records
                          .where((record) => record.checkOutAt == null)
                          .length
                          .toString(),
                      icon: Icons.login_rounded,
                    ),
                  ),
                  Expanded(
                    child: _AttendanceMetric(
                      label: 'Checked out',
                      value: viewModel.records
                          .where((record) => record.checkOutAt != null)
                          .length
                          .toString(),
                      icon: Icons.task_alt_rounded,
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (viewModel.successMessage != null)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(
                viewModel.successMessage!,
                style: TextStyle(color: Theme.of(context).colorScheme.primary),
              ),
            ),
          if (viewModel.errorMessage != null)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(
                viewModel.errorMessage!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
          const SizedBox(height: 20),
          Text(
            viewModel.fromDate == null && viewModel.toDate == null
                ? "Today's attendance"
                : 'Attendance history',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 8),
          if (viewModel.isBusy && viewModel.records.isEmpty)
            const Center(child: CircularProgressIndicator())
          else if (viewModel.records.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(20),
                child: Text('No attendance records for today yet.'),
              ),
            )
          else
            ...viewModel.records.map(
              (record) => FutureBuilder<Member?>(
                future: locator<AppDatabase>().memberDao.getMemberById(
                  record.memberId,
                ),
                builder: (context, snapshot) {
                  final member = snapshot.data;
                  return Card(
                    margin: const EdgeInsets.symmetric(vertical: 6),
                    child: ListTile(
                      leading: const CircleAvatar(
                        child: Icon(Icons.fitness_center_rounded),
                      ),
                      title: Text(
                        member?.fullName ?? 'Member #${record.memberId}',
                      ),
                      subtitle: Text(
                        'In: ${TimeOfDay.fromDateTime(record.checkInAt).format(context)}'
                        '  •  ${record.checkOutAt == null ? 'Currently inside' : 'Out: ${TimeOfDay.fromDateTime(record.checkOutAt!).format(context)}'}',
                      ),
                      trailing: record.checkOutAt == null
                          ? IconButton(
                              tooltip: 'Check out',
                              onPressed: viewModel.isBusy
                                  ? null
                                  : () => viewModel.checkOut(record.id),
                              icon: const Icon(Icons.logout_rounded),
                            )
                          : const Icon(Icons.check_circle_outline_rounded),
                    ),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }

  @override
  AttendanceViewModel viewModelBuilder(BuildContext context) =>
      AttendanceViewModel();

  @override
  void onViewModelReady(AttendanceViewModel viewModel) {
    viewModel.initialise();
    super.onViewModelReady(viewModel);
  }
}

class _AttendanceMetric extends StatelessWidget {
  const _AttendanceMetric({
    required this.label,
    required this.value,
    required this.icon,
  });

  final String label;
  final String value;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Icon(icon, color: Theme.of(context).colorScheme.primary),
        const SizedBox(height: 6),
        Text(
          value,
          style: Theme.of(
            context,
          ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
        ),
        Text(
          label,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ],
    );
  }
}
