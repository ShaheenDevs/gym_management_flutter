// ignore_for_file: use_build_context_synchronously

import 'package:flutter/material.dart';
import 'package:gym_management_flutter/app/app.locator.dart';
import 'package:gym_management_flutter/auth/auth_session_service.dart';
import 'package:gym_management_flutter/auth/role_permissions.dart';
import 'package:gym_management_flutter/database/app_database.dart';
import 'package:stacked/stacked.dart';

import '../../common/preference_tab_bar.dart';
import 'operations_viewmodel.dart';

class OperationsView extends StackedView<OperationsViewModel> {
  const OperationsView({super.key});

  @override
  Widget builder(BuildContext context, OperationsViewModel vm, Widget? child) {
    final canEquipment = locator<AuthSessionService>().can(
      AppPermission.manageEquipment,
    );
    final canNotifications = locator<AuthSessionService>().can(
      AppPermission.manageNotifications,
    );
    if (!canEquipment && !canNotifications) {
      return const Scaffold(
        body: Center(
          child: Text('You do not have permission to access operations.'),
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
              title: const Text('Equipment & Reminders'),
              bottom: const PreferenceTabBar(
                isScrollable: true,
                tabs: [
                  PreferenceTab(
                    label: 'Equipment',
                    icon: Icons.fitness_center_rounded,
                  ),
                  PreferenceTab(
                    label: 'Maintenance',
                    icon: Icons.build_circle_outlined,
                  ),
                  PreferenceTab(
                    label: 'Reminders',
                    icon: Icons.notifications_active_outlined,
                  ),
                ],
              ),
            ),
            floatingActionButton: FloatingActionButton.extended(
              onPressed: vm.isBusy
                  ? null
                  : () {
                      if (tabs.index == 0 && canEquipment) {
                        _showEquipmentForm(context, vm);
                      } else if (tabs.index == 1 && canEquipment) {
                        _showMaintenanceForm(context, vm);
                      } else if (tabs.index == 2 && canNotifications) {
                        _showReminderForm(context, vm);
                      }
                    },
              icon: const Icon(Icons.add_rounded),
              label: const Text('Add record'),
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
                          vm.equipment.isEmpty &&
                          vm.maintenance.isEmpty &&
                          vm.notifications.isEmpty
                      ? const Center(child: CircularProgressIndicator())
                      : TabBarView(
                          children: [
                            canEquipment
                                ? _equipmentTab(context, vm)
                                : const _PermissionMessage(),
                            canEquipment
                                ? _maintenanceTab(context, vm)
                                : const _PermissionMessage(),
                            canNotifications
                                ? _remindersTab(context, vm)
                                : const _PermissionMessage(),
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

  Widget _equipmentTab(BuildContext context, OperationsViewModel vm) {
    if (vm.equipment.isEmpty) {
      return const _EmptyOperationsState(
        icon: Icons.fitness_center_rounded,
        title: 'No equipment registered',
        message:
            'Add machines, weights and gym assets with purchase and warranty details.',
      );
    }
    return RefreshIndicator(
      onRefresh: vm.initialise,
      child: ListView.builder(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
        itemCount: vm.equipment.length,
        itemBuilder: (context, index) {
          final item = vm.equipment[index];
          final historyCount = vm.maintenance
              .where((entry) => entry.equipmentId == item.id)
              .length;
          return Card(
            child: ExpansionTile(
              leading: CircleAvatar(child: Icon(_equipmentIcon(item.category))),
              title: Text(
                item.name,
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
              subtitle: Text(
                '${item.category} • ${item.condition.toUpperCase()} • ${item.status.toUpperCase()}\n'
                '${item.brand ?? 'No brand'}${item.model == null ? '' : ' / ${item.model}'}'
                '${item.location == null ? '' : ' • ${item.location}'}',
              ),
              childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
              children: [
                _detailLine('Serial number', item.serialNumber ?? '—'),
                _detailLine('Purchase date', _date(item.purchaseDate)),
                _detailLine(
                  'Purchase cost',
                  _money(item.purchaseCostMinorUnits),
                ),
                _detailLine('Warranty ends', _date(item.warrantyEndDate)),
                _detailLine('Maintenance records', historyCount.toString()),
                if (item.notes != null) _detailLine('Notes', item.notes!),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    OutlinedButton.icon(
                      onPressed: () =>
                          _showEquipmentForm(context, vm, item: item),
                      icon: const Icon(Icons.edit_outlined),
                      label: const Text('Edit'),
                    ),
                    PopupMenuButton<String>(
                      tooltip: 'Change equipment status',
                      onSelected: (value) => _run(
                        context,
                        () => vm.setEquipmentStatus(item.id, value),
                      ),
                      itemBuilder: (_) => const [
                        PopupMenuItem(
                          value: 'active',
                          child: Text('Set active'),
                        ),
                        PopupMenuItem(
                          value: 'maintenance',
                          child: Text('Set in maintenance'),
                        ),
                        PopupMenuItem(
                          value: 'retired',
                          child: Text('Retire equipment'),
                        ),
                      ],
                      child: const Chip(label: Text('Change status')),
                    ),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _maintenanceTab(BuildContext context, OperationsViewModel vm) {
    if (vm.maintenance.isEmpty) {
      return const _EmptyOperationsState(
        icon: Icons.build_circle_outlined,
        title: 'No maintenance history',
        message:
            'Schedule service, record repair costs and set the next maintenance date.',
      );
    }
    return RefreshIndicator(
      onRefresh: vm.initialise,
      child: ListView.builder(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
        itemCount: vm.maintenance.length,
        itemBuilder: (context, index) {
          final entry = vm.maintenance[index];
          final equipmentName =
              vm.equipmentName(entry.equipmentId) ??
              'Equipment #${entry.equipmentId}';
          return Card(
            child: ListTile(
              isThreeLine: true,
              leading: const CircleAvatar(child: Icon(Icons.handyman_outlined)),
              title: Text(
                entry.maintenanceType,
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
              subtitle: Text(
                '$equipmentName • ${_date(entry.performedAt)}\n'
                '${entry.description}\n'
                'Cost: ${_money(entry.costMinorUnits)}'
                '${entry.nextDueAt == null ? '' : ' • Next: ${_date(entry.nextDueAt)}'}',
              ),
              trailing: PopupMenuButton<String>(
                tooltip: 'Update maintenance status',
                onSelected: (value) => _run(
                  context,
                  () => vm.setMaintenanceStatus(entry.id, value),
                ),
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'scheduled', child: Text('Scheduled')),
                  PopupMenuItem(
                    value: 'in_progress',
                    child: Text('In progress'),
                  ),
                  PopupMenuItem(value: 'completed', child: Text('Completed')),
                  PopupMenuItem(value: 'cancelled', child: Text('Cancelled')),
                ],
                child: _StatusPill(status: entry.status),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _remindersTab(BuildContext context, OperationsViewModel vm) {
    return RefreshIndicator(
      onRefresh: vm.initialise,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
        children: [
          Card(
            child: ListTile(
              leading: const CircleAvatar(
                child: Icon(Icons.notifications_active_outlined),
              ),
              title: const Text(
                'Offline reminder centre',
                style: TextStyle(fontWeight: FontWeight.w800),
              ),
              subtitle: Text(
                '${vm.unreadCount} unread • ${vm.notifications.length} active reminders\n'
                'Future reminders are scheduled on this device and restored after reboot.',
              ),
              trailing: TextButton.icon(
                onPressed: vm.requestPhoneNotificationPermission,
                icon: const Icon(Icons.notifications_outlined),
                label: const Text('Enable phone alerts'),
              ),
            ),
          ),
          if (vm.notifications.isEmpty)
            const _EmptyOperationsState(
              icon: Icons.notifications_none_rounded,
              title: 'You are all caught up',
              message:
                  'No active reminders. New local reminders appear as records become due.',
            )
          else
            ...vm.notifications.map(
              (item) => Card(
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: item.readAt == null
                        ? Theme.of(context).colorScheme.primaryContainer
                        : Theme.of(context).colorScheme.surfaceContainerHighest,
                    child: Icon(_notificationIcon(item.notificationType)),
                  ),
                  title: Text(
                    item.title,
                    style: TextStyle(
                      fontWeight: item.readAt == null
                          ? FontWeight.w900
                          : FontWeight.w600,
                    ),
                  ),
                  subtitle: Text(
                    '${item.message}\n${_dateTime(item.scheduledAt)} • ${item.notificationType.replaceAll('_', ' ')}',
                  ),
                  isThreeLine: true,
                  trailing: PopupMenuButton<String>(
                    onSelected: (value) => _run(
                      context,
                      () => value == 'read'
                          ? vm.markRead(item.id)
                          : vm.dismiss(item.id),
                    ),
                    itemBuilder: (_) => [
                      if (item.readAt == null)
                        const PopupMenuItem(
                          value: 'read',
                          child: Text('Mark as read'),
                        ),
                      const PopupMenuItem(
                        value: 'dismiss',
                        child: Text('Dismiss'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _showEquipmentForm(
    BuildContext context,
    OperationsViewModel vm, {
    GymEquipmentData? item,
  }) async {
    final name = TextEditingController(text: item?.name ?? '');
    final category = TextEditingController(text: item?.category ?? 'General');
    final brand = TextEditingController(text: item?.brand ?? '');
    final model = TextEditingController(text: item?.model ?? '');
    final serial = TextEditingController(text: item?.serialNumber ?? '');
    final cost = TextEditingController(
      text: item == null
          ? ''
          : (item.purchaseCostMinorUnits / 100).toStringAsFixed(2),
    );
    final location = TextEditingController(text: item?.location ?? '');
    final notes = TextEditingController(text: item?.notes ?? '');
    DateTime? purchaseDate = item?.purchaseDate;
    DateTime? warrantyDate = item?.warrantyEndDate;
    String condition = item?.condition ?? 'good';
    String status = item?.status ?? 'active';

    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          title: Text(item == null ? 'Add equipment' : 'Edit equipment'),
          content: SizedBox(
            width: 520,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _field(name, 'Equipment name'),
                  _field(category, 'Category'),
                  _field(brand, 'Brand'),
                  _field(model, 'Model'),
                  _field(serial, 'Serial number'),
                  _field(cost, 'Purchase cost (PKR)', numeric: true),
                  _field(location, 'Gym location / room'),
                  _field(notes, 'Notes', maxLines: 2),
                  DropdownButtonFormField<String>(
                    initialValue: condition,
                    decoration: const InputDecoration(labelText: 'Condition'),
                    items: const [
                      DropdownMenuItem(
                        value: 'excellent',
                        child: Text('Excellent'),
                      ),
                      DropdownMenuItem(value: 'good', child: Text('Good')),
                      DropdownMenuItem(value: 'fair', child: Text('Fair')),
                      DropdownMenuItem(value: 'poor', child: Text('Poor')),
                    ],
                    onChanged: (value) =>
                        setState(() => condition = value ?? 'good'),
                  ),
                  DropdownButtonFormField<String>(
                    initialValue: status,
                    decoration: const InputDecoration(
                      labelText: 'Availability / status',
                    ),
                    items: const [
                      DropdownMenuItem(value: 'active', child: Text('Active')),
                      DropdownMenuItem(
                        value: 'maintenance',
                        child: Text('In maintenance'),
                      ),
                      DropdownMenuItem(
                        value: 'retired',
                        child: Text('Retired'),
                      ),
                    ],
                    onChanged: (value) =>
                        setState(() => status = value ?? 'active'),
                  ),
                  _dateButton(
                    context,
                    label: 'Purchase date',
                    value: purchaseDate,
                    onPicked: (value) => setState(() => purchaseDate = value),
                  ),
                  _dateButton(
                    context,
                    label: 'Warranty end date',
                    value: warrantyDate,
                    onPicked: (value) => setState(() => warrantyDate = value),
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
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );

    if (saved == true) {
      final parsedCost = _minor(cost.text);
      if (name.text.trim().isEmpty || parsedCost == null || parsedCost < 0) {
        _message(
          context,
          'Enter an equipment name and a valid non-negative cost.',
        );
        return;
      }
      await _run(context, () async {
        if (item == null) {
          await vm.addEquipment(
            name: name.text,
            category: category.text,
            brand: brand.text,
            model: model.text,
            serialNumber: serial.text,
            purchaseDate: purchaseDate,
            purchaseCostMinorUnits: parsedCost,
            warrantyEndDate: warrantyDate,
            condition: condition,
            status: status,
            location: location.text,
            notes: notes.text,
          );
        } else {
          await vm.updateEquipment(
            item: item,
            name: name.text,
            category: category.text,
            brand: brand.text,
            model: model.text,
            serialNumber: serial.text,
            purchaseDate: purchaseDate,
            purchaseCostMinorUnits: parsedCost,
            warrantyEndDate: warrantyDate,
            condition: condition,
            status: status,
            location: location.text,
            notes: notes.text,
          );
        }
      });
    }
  }

  Future<void> _showMaintenanceForm(
    BuildContext context,
    OperationsViewModel vm,
  ) async {
    final availableEquipment = vm.equipment
        .where((item) => item.status != 'retired')
        .toList();
    if (availableEquipment.isEmpty) {
      _message(
        context,
        'Add active equipment before creating a maintenance record.',
      );
      return;
    }
    final type = TextEditingController();
    final description = TextEditingController();
    final cost = TextEditingController(text: '0');
    final performedBy = TextEditingController();
    int equipmentId = availableEquipment.first.id;
    DateTime performedAt = DateTime.now();
    DateTime? nextDueAt;
    String status = 'scheduled';

    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          title: const Text('Schedule maintenance'),
          content: SizedBox(
            width: 500,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  DropdownButtonFormField<int>(
                    initialValue: equipmentId,
                    decoration: const InputDecoration(labelText: 'Equipment'),
                    items: availableEquipment
                        .map(
                          (item) => DropdownMenuItem(
                            value: item.id,
                            child: Text(item.name),
                          ),
                        )
                        .toList(),
                    onChanged: (value) =>
                        setState(() => equipmentId = value ?? equipmentId),
                  ),
                  _field(type, 'Maintenance type (e.g. Service, Repair)'),
                  _field(description, 'Work description', maxLines: 3),
                  _field(cost, 'Cost (PKR)', numeric: true),
                  _field(performedBy, 'Technician / vendor'),
                  _dateButton(
                    context,
                    label: 'Maintenance date',
                    value: performedAt,
                    onPicked: (value) =>
                        setState(() => performedAt = value ?? performedAt),
                  ),
                  _dateButton(
                    context,
                    label: 'Next due date',
                    value: nextDueAt,
                    onPicked: (value) => setState(() => nextDueAt = value),
                  ),
                  DropdownButtonFormField<String>(
                    initialValue: status,
                    decoration: const InputDecoration(labelText: 'Status'),
                    items: const [
                      DropdownMenuItem(
                        value: 'scheduled',
                        child: Text('Scheduled'),
                      ),
                      DropdownMenuItem(
                        value: 'in_progress',
                        child: Text('In progress'),
                      ),
                      DropdownMenuItem(
                        value: 'completed',
                        child: Text('Completed'),
                      ),
                    ],
                    onChanged: (value) =>
                        setState(() => status = value ?? 'scheduled'),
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
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );

    if (saved == true) {
      final parsedCost = _minor(cost.text);
      if (type.text.trim().isEmpty ||
          description.text.trim().isEmpty ||
          parsedCost == null ||
          parsedCost < 0) {
        _message(
          context,
          'Enter maintenance type, description and a valid cost.',
        );
        return;
      }
      await _run(
        context,
        () => vm.addMaintenance(
          equipmentId: equipmentId,
          maintenanceType: type.text,
          description: description.text,
          costMinorUnits: parsedCost,
          performedBy: performedBy.text,
          performedAt: performedAt,
          nextDueAt: nextDueAt,
          status: status,
        ),
      );
    }
  }

  Future<void> _showReminderForm(
    BuildContext context,
    OperationsViewModel vm,
  ) async {
    final title = TextEditingController();
    final message = TextEditingController();
    DateTime scheduledAt = DateTime.now().add(const Duration(hours: 1));
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          title: const Text('Create local reminder'),
          content: SizedBox(
            width: 420,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _field(title, 'Reminder title'),
                _field(message, 'Details (optional)', maxLines: 3),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: () async {
                      final date = await showDatePicker(
                        context: dialogContext,
                        initialDate: scheduledAt,
                        firstDate: DateTime(2000),
                        lastDate: DateTime(2100),
                      );
                      if (date == null) return;
                      final time = await showTimePicker(
                        context: dialogContext,
                        initialTime: TimeOfDay.fromDateTime(scheduledAt),
                      );
                      if (time != null) {
                        setState(
                          () => scheduledAt = DateTime(
                            date.year,
                            date.month,
                            date.day,
                            time.hour,
                            time.minute,
                          ),
                        );
                      }
                    },
                    icon: const Icon(Icons.schedule_rounded),
                    label: Text(_dateTime(scheduledAt)),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Save reminder'),
            ),
          ],
        ),
      ),
    );
    if (saved == true) {
      if (title.text.trim().isEmpty) {
        _message(context, 'Reminder title is required.');
        return;
      }
      await _run(
        context,
        () => vm.createReminder(
          title: title.text,
          message: message.text,
          scheduledAt: scheduledAt,
        ),
      );
    }
  }

  Widget _field(
    TextEditingController controller,
    String label, {
    bool numeric = false,
    int maxLines = 1,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: TextField(
      controller: controller,
      maxLines: maxLines,
      keyboardType: numeric
          ? const TextInputType.numberWithOptions(decimal: true)
          : TextInputType.text,
      decoration: InputDecoration(labelText: label),
    ),
  );

  Widget _dateButton(
    BuildContext context, {
    required String label,
    required DateTime? value,
    required ValueChanged<DateTime?> onPicked,
  }) => Align(
    alignment: Alignment.centerLeft,
    child: TextButton.icon(
      onPressed: () async {
        final date = await showDatePicker(
          context: context,
          initialDate: value ?? DateTime.now(),
          firstDate: DateTime(1950),
          lastDate: DateTime(2100),
        );
        if (date != null) onPicked(date);
      },
      icon: const Icon(Icons.calendar_month_rounded),
      label: Text('$label: ${_date(value)}'),
    ),
  );

  Widget _detailLine(String label, String value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 145,
          child: Text(
            label,
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
        Expanded(child: Text(value)),
      ],
    ),
  );

  Future<void> _run(
    BuildContext context,
    Future<void> Function() action,
  ) async {
    try {
      await action();
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Saved successfully.')));
      }
    } catch (error) {
      if (context.mounted) {
        _message(context, error.toString().replaceFirst('Bad state: ', ''));
      }
    }
  }

  void _message(BuildContext context, String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  String _date(DateTime? value) {
    if (value == null) return 'Not set';
    return '${value.day.toString().padLeft(2, '0')}/${value.month.toString().padLeft(2, '0')}/${value.year}';
  }

  String _dateTime(DateTime value) =>
      '${_date(value)} ${value.hour.toString().padLeft(2, '0')}:${value.minute.toString().padLeft(2, '0')}';

  String _money(int minorUnits) =>
      'PKR ${(minorUnits / 100).toStringAsFixed(2)}';

  int? _minor(String value) {
    final amount = double.tryParse(value.trim());
    if (amount == null || !amount.isFinite) return null;
    return (amount * 100).round();
  }

  IconData _equipmentIcon(String category) {
    final value = category.toLowerCase();
    if (value.contains('cardio') || value.contains('tread')) {
      return Icons.directions_run_rounded;
    }
    if (value.contains('weight') || value.contains('strength')) {
      return Icons.fitness_center_rounded;
    }
    if (value.contains('machine')) return Icons.precision_manufacturing_rounded;
    return Icons.sports_gymnastics_rounded;
  }

  IconData _notificationIcon(String type) {
    switch (type) {
      case 'membership_expiry':
        return Icons.event_busy_rounded;
      case 'payment_due':
        return Icons.payment_rounded;
      case 'birthday':
        return Icons.cake_rounded;
      case 'low_stock':
        return Icons.inventory_2_rounded;
      case 'maintenance_due':
        return Icons.build_circle_outlined;
      case 'warranty_expiry':
        return Icons.verified_user_outlined;
      default:
        return Icons.notifications_active_outlined;
    }
  }

  @override
  OperationsViewModel viewModelBuilder(BuildContext context) =>
      OperationsViewModel();

  @override
  void onViewModelReady(OperationsViewModel viewModel) =>
      viewModel.initialise();
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.status});
  final String status;

  @override
  Widget build(BuildContext context) {
    return Chip(
      label: Text(
        status.replaceAll('_', ' '),
        style: const TextStyle(fontSize: 11),
      ),
      visualDensity: VisualDensity.compact,
    );
  }
}

class _PermissionMessage extends StatelessWidget {
  const _PermissionMessage();

  @override
  Widget build(BuildContext context) =>
      const Center(child: Text('This section is not available for your role.'));
}

class _EmptyOperationsState extends StatelessWidget {
  const _EmptyOperationsState({
    required this.icon,
    required this.title,
    required this.message,
  });

  final IconData icon;
  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 52, color: Theme.of(context).colorScheme.primary),
            const SizedBox(height: 14),
            Text(title, style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 8),
            Text(message, textAlign: TextAlign.center),
          ],
        ),
      ),
    );
  }
}
