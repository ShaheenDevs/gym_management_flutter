import 'package:flutter/material.dart';
import 'package:gym_management_flutter/app/app.locator.dart';
import 'package:gym_management_flutter/database/app_database.dart';
import 'package:stacked/stacked.dart';

import 'attendance_qr_scanner_view.dart';

import 'attendance_viewmodel.dart';

class AttendanceView extends StackedView<AttendanceViewModel> {
  const AttendanceView({super.key});

  @override
  Widget builder(BuildContext context, AttendanceViewModel viewModel, Widget? child) {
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
                  Text('Member check-in', style: Theme.of(context).textTheme.titleLarge),
                  const SizedBox(height: 8),
                  const Text('Enter the member code printed on the membership card.'),
                  const SizedBox(height: 12),
                  TextField(
                    enabled: !viewModel.isBusy,
                    textCapitalization: TextCapitalization.characters,
                    decoration: const InputDecoration(
                      labelText: 'Member ID / Code',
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
          if (viewModel.successMessage != null)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(viewModel.successMessage!,
                  style: TextStyle(color: Theme.of(context).colorScheme.primary)),
            ),
          if (viewModel.errorMessage != null)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(viewModel.errorMessage!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error)),
            ),
          const SizedBox(height: 20),
          Text("Today's attendance", style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 8),
          if (viewModel.isBusy && viewModel.records.isEmpty)
            const Center(child: CircularProgressIndicator())
          else if (viewModel.records.isEmpty)
            const Card(child: Padding(
              padding: EdgeInsets.all(20),
              child: Text('No attendance records for today yet.'),
            ))
          else
            ...viewModel.records.map((record) => FutureBuilder<Member?>(
              future: locator<AppDatabase>().memberDao.getMemberById(record.memberId),
              builder: (context, snapshot) {
                final member = snapshot.data;
                return Card(
                  child: ListTile(
                    leading: const CircleAvatar(child: Icon(Icons.fitness_center_rounded)),
                    title: Text(member?.fullName ?? 'Member #${record.memberId}'),
                    subtitle: Text(
                      'In: ${TimeOfDay.fromDateTime(record.checkInAt).format(context)}'
                      '  •  ${record.checkOutAt == null ? 'Currently inside' : 'Out: ${TimeOfDay.fromDateTime(record.checkOutAt!).format(context)}'}',
                    ),
                    trailing: record.checkOutAt == null
                        ? IconButton(
                            tooltip: 'Check out',
                            onPressed: viewModel.isBusy ? null : () => viewModel.checkOut(record.id),
                            icon: const Icon(Icons.logout_rounded),
                          )
                        : const Icon(Icons.check_circle_outline_rounded),
                  ),
                );
              },
            )),
        ],
      ),
    );
  }

  @override
  AttendanceViewModel viewModelBuilder(BuildContext context) => AttendanceViewModel();

  @override
  void onViewModelReady(AttendanceViewModel viewModel) {
    viewModel.initialise();
    super.onViewModelReady(viewModel);
  }
}
