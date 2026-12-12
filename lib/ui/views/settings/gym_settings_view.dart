import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:gym_management_flutter/app/app.locator.dart';
import 'package:gym_management_flutter/auth/auth_session_service.dart';
import 'package:gym_management_flutter/services/database_backup_service.dart';
import 'package:stacked/stacked.dart';

import '../../common/app_theme.dart';
import '../../common/reauthenticate_dialog.dart';
import '../dashboard/dashboard_shortcuts.dart';
import '../auth/password_change_view.dart';
import 'gym_settings_viewmodel.dart';

class GymSettingsView extends StackedView<GymSettingsViewModel> {
  const GymSettingsView({super.key});

  @override
  Widget builder(
    BuildContext context,
    GymSettingsViewModel viewModel,
    Widget? child,
  ) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final session = locator<AuthSessionService>();
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: Text(
          viewModel.canManageSettings ? 'Gym Settings' : 'Dashboard Settings',
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
      body: Stack(
        children: [
          const _SettingsBackdrop(),
          SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 680),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(20),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(28),
                    child: BackdropFilter(
                      filter: ImageFilter.blur(sigmaX: 22, sigmaY: 22),
                      child: Container(
                        padding: const EdgeInsets.all(22),
                        decoration: BoxDecoration(
                          color: dark
                              ? const Color(0xFF302B49).withValues(alpha: 0.78)
                              : Colors.white.withValues(alpha: 0.64),
                          borderRadius: BorderRadius.circular(28),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.72),
                          ),
                        ),
                        child: Form(
                          key: viewModel.formKey,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'ACCOUNT SECURITY',
                                style: Theme.of(context).textTheme.labelLarge?.copyWith(
                                  color: dark ? Colors.white70 : AppTheme.mutedInk,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 1.2,
                                ),
                              ),
                              const SizedBox(height: 10),
                              ListTile(
                                contentPadding: EdgeInsets.zero,
                                leading: const CircleAvatar(child: Icon(Icons.lock_reset_rounded)),
                                title: const Text('Change my password'),
                                subtitle: const Text('Verify your current password before updating it.'),
                                trailing: const Icon(Icons.chevron_right_rounded),
                                onTap: () => Navigator.of(context).push(
                                  MaterialPageRoute<void>(
                                    builder: (_) => const PasswordChangeView(),
                                  ),
                                ),
                              ),
                              const Divider(height: 24),
                              if (viewModel.canManageSettings) ...[
                                Text(
                                  'BUSINESS PROFILE',
                                  style: Theme.of(context).textTheme.labelLarge
                                      ?.copyWith(
                                        color: dark
                                            ? Colors.white70
                                            : AppTheme.mutedInk,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: 1.2,
                                      ),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  'These details are saved locally and can be '
                                  'used later on receipts and reports.',
                                  style: Theme.of(context).textTheme.bodyMedium,
                                ),
                                const SizedBox(height: 22),
                                _field(
                                  controller: viewModel.gymNameController,
                                  label: 'Gym name',
                                  icon: Icons.fitness_center_rounded,
                                  required: true,
                                ),
                                _field(
                                  controller: viewModel.phoneController,
                                  label: 'Phone number',
                                  icon: Icons.phone_rounded,
                                  keyboardType: TextInputType.phone,
                                ),
                                _field(
                                  controller: viewModel.emailController,
                                  label: 'Email address',
                                  icon: Icons.email_rounded,
                                  keyboardType: TextInputType.emailAddress,
                                ),
                                _field(
                                  controller: viewModel.addressController,
                                  label: 'Business address',
                                  icon: Icons.location_on_rounded,
                                  maxLines: 2,
                                ),
                                _field(
                                  controller: viewModel.currencyController,
                                  label: 'Currency code (e.g. PKR)',
                                  icon: Icons.currency_exchange_rounded,
                                  required: true,
                                ),
                                const SizedBox(height: 12),
                                DropdownButtonFormField<int>(
                                  value: viewModel.sessionTimeoutMinutes,
                                  decoration: const InputDecoration(
                                    labelText: 'Automatic session lock',
                                    prefixIcon: Icon(Icons.lock_clock_rounded),
                                    helperText: 'Lock after inactivity or when the app goes to background.',
                                  ),
                                  items: [
                                    for (final minutes in GymSettingsViewModel.sessionTimeoutOptions)
                                      DropdownMenuItem(
                                        value: minutes,
                                        child: Text('$minutes minute${minutes == 1 ? '' : 's'}'),
                                      ),
                                  ],
                                  onChanged: viewModel.isBusy
                                      ? null
                                      : (value) {
                                          if (value != null) viewModel.setSessionTimeout(value);
                                        },
                                ),
                                const SizedBox(height: 8),
                                if (viewModel.feedbackMessage != null) ...[
                                  Text(
                                    viewModel.feedbackMessage!,
                                    style: TextStyle(
                                      color: viewModel.saved
                                          ? const Color(0xFF23845E)
                                          : Theme.of(context).colorScheme.error,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                ],
                                SizedBox(
                                  width: double.infinity,
                                  child: FilledButton.icon(
                                    onPressed: viewModel.isBusy
                                        ? null
                                        : viewModel.save,
                                    icon: viewModel.isBusy
                                        ? const SizedBox(
                                            width: 18,
                                            height: 18,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                            ),
                                          )
                                        : const Icon(Icons.save_rounded),
                                    label: const Text('Save gym settings'),
                                  ),
                                ),
                                const SizedBox(height: 28),
                                _backupSection(context, viewModel),
                                const SizedBox(height: 26),
                                _securityActivitySection(context, viewModel),
                                const SizedBox(height: 24),
                                _activeSessionsSection(context, viewModel),
                              ],
                              const SizedBox(height: 28),
                              Text(
                                'DASHBOARD SHORTCUTS',
                                style: Theme.of(context).textTheme.labelLarge
                                    ?.copyWith(
                                      color: dark
                                          ? Colors.white70
                                          : AppTheme.mutedInk,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: 1.2,
                                    ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                'Choose up to four shortcuts for the dashboard '
                                'bottom bar. These choices apply to everyone '
                                'using this device.',
                                style: Theme.of(context).textTheme.bodyMedium,
                              ),
                              const SizedBox(height: 12),
                              for (final option
                                  in dashboardShortcutOptions) ...[
                                Builder(
                                  builder: (context) {
                                    final selected = viewModel
                                        .selectedShortcutIds
                                        .contains(option.id);
                                    final available = option.isAvailableFor(
                                      session,
                                    );
                                    final availableSelectedCount =
                                        dashboardShortcutOptions
                                            .where(
                                              (item) =>
                                                  item.isAvailableFor(
                                                    session,
                                                  ) &&
                                                  viewModel.selectedShortcutIds
                                                      .contains(item.id),
                                            )
                                            .length;
                                    return CheckboxListTile(
                                      contentPadding: EdgeInsets.zero,
                                      secondary: Icon(option.icon),
                                      title: Text(option.label),
                                      subtitle: available
                                          ? null
                                          : const Text(
                                              'Not available for your account',
                                            ),
                                      value: selected,
                                      onChanged:
                                          !available ||
                                              viewModel.isBusy ||
                                              (selected &&
                                                  availableSelectedCount <= 1) ||
                                              (!selected &&
                                                  viewModel.selectedShortcutIds
                                                          .length >=
                                                      4)
                                          ? null
                                          : (value) {
                                              viewModel.toggleShortcut(
                                                option.id,
                                                value ?? false,
                                              );
                                            },
                                      controlAffinity:
                                          ListTileControlAffinity.trailing,
                                    );
                                  },
                                ),
                              ],
                              if (viewModel.selectedShortcutIds.length >= 4)
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 12),
                                  child: Text(
                                    'You can select up to four shortcuts.',
                                    style: Theme.of(
                                      context,
                                    ).textTheme.bodySmall,
                                  ),
                                ),
                              if (viewModel.shortcutFeedbackMessage != null) ...[
                                Text(
                                  viewModel.shortcutFeedbackMessage!,
                                  style: TextStyle(
                                    color: viewModel.shortcutsSaved
                                        ? const Color(0xFF23845E)
                                        : viewModel.shortcutFeedbackMessage!
                                              .contains('could not')
                                        ? Theme.of(context).colorScheme.error
                                        : AppTheme.mutedInk,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(height: 12),
                              ],
                              SizedBox(
                                width: double.infinity,
                                child: FilledButton.icon(
                                  onPressed:
                                      viewModel.isBusy ||
                                          viewModel.selectedShortcutIds.isEmpty
                                      ? null
                                      : viewModel.saveShortcuts,
                                  icon: viewModel.isBusy
                                      ? const SizedBox(
                                          width: 18,
                                          height: 18,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                          ),
                                        )
                                      : const Icon(Icons.save_rounded),
                                  label: const Text('Save shortcuts'),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _securityActivitySection(BuildContext context, GymSettingsViewModel viewModel) {
    final theme = Theme.of(context);
    final lockedAccounts = viewModel.accountSecurityStatuses.where((entry) =>
      entry.lockedUntil != null && entry.lockedUntil!.isAfter(DateTime.now())).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('SECURITY DASHBOARD', style: theme.textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w800, letterSpacing: 1.2)),
        const SizedBox(height: 6),
        const Text('Review recent sign-ins, failed attempts, account lockouts and administrative security changes. Passwords are never recorded.'),
        const SizedBox(height: 14),
        const Text('The selected retention period is saved with the main “Save gym settings” action. Cleanup is manual; older events are not deleted automatically.'),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: DropdownButtonFormField<int>(
                value: viewModel.securityLogRetentionDays,
                decoration: const InputDecoration(
                  labelText: 'Audit log retention',
                  helperText: 'Choose how long security events are kept.',
                  prefixIcon: Icon(Icons.history_rounded),
                ),
                items: [
                  for (final days in GymSettingsViewModel.securityLogRetentionOptions)
                    DropdownMenuItem(value: days, child: Text('$days days')),
                ],
                onChanged: viewModel.isBusy
                    ? null
                    : (value) {
                        if (value != null) viewModel.setSecurityLogRetentionDays(value);
                      },
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            OutlinedButton.icon(
              onPressed: viewModel.isBusy ? null : () async {
                if (await requirePasswordReauthentication(
                  context,
                  action: 'export the security audit log',
                )) {
                  await viewModel.exportSecurityLogs();
                }
              },
              icon: const Icon(Icons.file_download_outlined),
              label: const Text('Export CSV'),
            ),
            OutlinedButton.icon(
              onPressed: viewModel.isBusy ? null : () async {
                if (!await requirePasswordReauthentication(
                  context,
                  action: 'delete security logs older than ${viewModel.securityLogRetentionDays} days',
                )) return;
                final confirmed = await showDialog<bool>(
                  context: context,
                  builder: (dialogContext) => AlertDialog(
                    title: const Text('Clean up old security logs?'),
                    content: Text('This permanently deletes audit events older than ${viewModel.securityLogRetentionDays} days. Export a copy first if you need an archive.'),
                    actions: [
                      TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Cancel')),
                      FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('Delete old logs')),
                    ],
                  ),
                );
                if (confirmed == true) {
                  final deleted = await viewModel.purgeSecurityLogs();
                  if (context.mounted && deleted != null) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('Deleted $deleted old security event(s).')),
                    );
                  }
                }
              },
              icon: const Icon(Icons.delete_sweep_outlined),
              label: const Text('Clean old logs'),
            ),
          ],
        ),
        const SizedBox(height: 14),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _securityMetric(context, 'Events today', viewModel.securityEventsToday, Icons.today_rounded),
            _securityMetric(context, 'Failed events', viewModel.failedSecurityEvents, Icons.warning_amber_rounded),
            _securityMetric(context, 'Locked accounts', viewModel.lockedAccountCount, Icons.lock_clock_rounded),
          ],
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: DropdownButtonFormField<String>(
                value: viewModel.securityEventFilter,
                decoration: const InputDecoration(labelText: 'Filter activity'),
                items: const [
                  DropdownMenuItem(value: 'all', child: Text('All events')),
                  DropdownMenuItem(value: 'today', child: Text('Today')),
                  DropdownMenuItem(value: 'failed', child: Text('Failed attempts')),
                  DropdownMenuItem(value: 'lockouts', child: Text('Lockouts')),
                  DropdownMenuItem(value: 'account', child: Text('Account changes')),
                ],
                onChanged: (value) {
                  if (value != null) viewModel.setSecurityEventFilter(value);
                },
              ),
            ),
            IconButton(
              tooltip: 'Refresh security dashboard',
              onPressed: viewModel.isBusy ? null : () async {
                await viewModel.loadSecurityActivity();
                await viewModel.loadAccountSecurityStatuses();
              },
              icon: const Icon(Icons.refresh_rounded),
            ),
          ],
        ),
        if (viewModel.securityActivityError != null)
          Text(viewModel.securityActivityError!, style: TextStyle(color: theme.colorScheme.error)),
        const SizedBox(height: 12),
        Text('ACCOUNT LOCKOUTS', style: theme.textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w800)),
        if (lockedAccounts.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 10),
            child: Text('No accounts are currently locked.'),
          )
        else
          for (final account in lockedAccounts)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.lock_clock_rounded, color: Colors.orange),
              title: Text(account.displayName),
              subtitle: Text('${account.username} • ${account.failedAttempts} failed attempts • until ${account.lockedUntil!.toLocal().toString().substring(0, 16)}'),
              trailing: TextButton(
                onPressed: viewModel.isBusy ? null : () async {
                  if (await requirePasswordReauthentication(
                    context,
                    action: 'unlock ${account.displayName}\'s account',
                  )) {
                    await viewModel.unlockAccount(account.accountId);
                  }
                },
                child: const Text('Unlock'),
              ),
            ),
        const Divider(height: 24),
        Text('RECENT ACTIVITY', style: theme.textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w800)),
        if (viewModel.filteredSecurityActivity.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 12),
            child: Text('No events match this filter.'),
          )
        else
          for (final event in viewModel.filteredSecurityActivity)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(
                event.eventType == 'login_succeeded'
                    ? Icons.verified_user_rounded
                    : event.eventType == 'account_locked'
                        ? Icons.lock_clock_rounded
                        : (event.eventType == 'login_failed' ||
                           event.eventType == 'login_blocked' ||
                           event.eventType == 'reauthentication_failed')
                            ? Icons.warning_amber_rounded
                            : Icons.security_rounded,
              ),
              title: Text('${event.eventType.replaceAll('_', ' ').toUpperCase()} • ${event.username}', maxLines: 2, overflow: TextOverflow.ellipsis),
              subtitle: Text([if (event.details != null) event.details!, event.occurredAt.toLocal().toString().substring(0, 16)].join(' • ')),
            ),
      ],
    );
  }

  Widget _securityMetric(BuildContext context, String label, int value, IconData icon) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 18),
          const SizedBox(width: 8),
          Text('$label: $value', style: const TextStyle(fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }

  Widget _activeSessionsSection(
    BuildContext context,
    GymSettingsViewModel viewModel,
  ) {
    final currentUser = locator<AuthSessionService>().currentUser;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'ACTIVE SESSIONS',
          style: Theme.of(context).textTheme.labelLarge?.copyWith(
            fontWeight: FontWeight.w800,
            letterSpacing: 1.2,
          ),
        ),
        const SizedBox(height: 6),
        const Text(
          'Review accounts currently signed in on this device. You can end another account session; the user must sign in again.',
        ),
        Align(
          alignment: Alignment.centerRight,
          child: TextButton.icon(
            onPressed: viewModel.isBusy ? null : viewModel.loadActiveSessions,
            icon: const Icon(Icons.refresh_rounded),
            label: const Text('Refresh'),
          ),
        ),
        if (viewModel.activeSessionsError != null)
          Text(
            viewModel.activeSessionsError!,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        if (viewModel.activeSessions.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 12),
            child: Text('No active account sessions found.'),
          )
        else
          for (final session in viewModel.activeSessions)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.account_circle_rounded),
              title: Text(session.displayName),
              subtitle: Text(
                '${session.username} • ${session.role.name} • '
                '${session.signedInAt.toLocal().toString().substring(0, 16)}',
              ),
              trailing: session.accountId == currentUser?.id
                  ? const Chip(label: Text('This device'))
                  : IconButton(
                      tooltip: 'End this session',
                      onPressed: viewModel.isBusy
                          ? null
                          : () async {
                              final confirm = await showDialog<bool>(
                                context: context,
                                builder: (dialogContext) => AlertDialog(
                                  title: const Text('End account session?'),
                                  content: Text(
                                    'Sign out ${session.displayName}? They will need to enter their password again.',
                                  ),
                                  actions: [
                                    TextButton(
                                      onPressed: () => Navigator.pop(dialogContext, false),
                                      child: const Text('Cancel'),
                                    ),
                                    FilledButton(
                                      onPressed: () => Navigator.pop(dialogContext, true),
                                      child: const Text('End session'),
                                    ),
                                  ],
                                ),
                              );
                              if (confirm == true && context.mounted) {
                                if (await requirePasswordReauthentication(
                                  context,
                                  action: 'end ${session.displayName}\'s active session',
                                )) {
                                  await viewModel.forceSignOut(session.accountId);
                                }
                              }
                            },
                      icon: const Icon(Icons.logout_rounded),
                    ),
            ),
      ],
    );
  }

  Widget _backupSection(
    BuildContext context,
    GymSettingsViewModel viewModel,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'DATA BACKUP',
          style: Theme.of(context).textTheme.labelLarge?.copyWith(
            color: Theme.of(context).brightness == Brightness.dark
                ? Colors.white70
                : AppTheme.mutedInk,
            fontWeight: FontWeight.w800,
            letterSpacing: 1.2,
          ),
        ),
        const SizedBox(height: 8),
        const Text(
          'Create a consistent, integrity-checked copy of your local gym '
          'database. The backup is stored in this app\'s private documents '
          'folder on this device. Native mobile and desktop database files and '
          'new local snapshots are encrypted with a key held by secure storage. '
          'Older snapshots created before this update may still be plaintext; '
          'they are accepted and encrypted when staged for restore. Use a '
          'password-protected export to move data to another installation. '
          'Keep that export password safe: the device key cannot be recovered '
          'if secure storage is lost. The web build does not use native SQLite '
          'file encryption. The latest '
          '10 verified backups are kept automatically; incomplete or damaged '
          'backups are never auto-deleted.',
        ),
        const SizedBox(height: 12),
        if (viewModel.backupFeedbackMessage != null) ...[
          Text(
            viewModel.backupFeedbackMessage!,
            style: TextStyle(
              color: viewModel.backupSaved
                  ? const Color(0xFF23845E)
                  : Theme.of(context).colorScheme.error,
              fontWeight: FontWeight.w600,
            ),
          ),
          if (viewModel.backupFileName != null) ...[
            const SizedBox(height: 6),
            Text(
              '${viewModel.backupFileName} • '
              '${(viewModel.backupFileSizeBytes! / 1024).toStringAsFixed(1)} KB',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
          const SizedBox(height: 12),
        ],
        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            onPressed: viewModel.isBusy ? null : viewModel.createDatabaseBackup,
            icon: viewModel.isBusy
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.backup_rounded),
            label: const Text('Create database backup'),
          ),
        ),
        const SizedBox(height: 10),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            onPressed: viewModel.isBusy
                ? null
                : () => _confirmRestore(context, viewModel),
            icon: const Icon(Icons.restore_rounded),
            label: const Text('Restore from backup'),
          ),
        ),
        const SizedBox(height: 10),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            onPressed: viewModel.isBusy
                ? null
                : () => _confirmEncryptedRestore(context, viewModel),
            icon: const Icon(Icons.lock_rounded),
            label: const Text('Restore encrypted backup'),
          ),
        ),
        if (viewModel.backupHistory.isNotEmpty) ...[
          const SizedBox(height: 16),
          Text(
            'BACKUP HISTORY',
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
              fontWeight: FontWeight.w800,
              letterSpacing: 1,
            ),
          ),
          const SizedBox(height: 6),
          for (final backup in viewModel.backupHistory)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.storage_rounded),
              title: Text(
                backup.createdAt.toLocal().toString().substring(0, 16),
              ),
              subtitle: Text(
                '${backup.fileName} • '
                '${(backup.fileSizeBytes / 1024).toStringAsFixed(1)} KB',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    tooltip: 'Share local database backup (device-bound if encrypted)',
                    onPressed: viewModel.isBusy
                        ? null
                        : () async {
                            if (await requirePasswordReauthentication(
                              context,
                              action: 'share a device-encrypted database backup',
                            )) {
                              await viewModel.shareBackup(backup);
                            }
                          },
                    icon: const Icon(Icons.share_rounded),
                  ),
                  IconButton(
                    tooltip: 'Export password-protected backup',
                    onPressed: viewModel.isBusy
                        ? null
                        : () => _promptEncryptedExport(context, viewModel, backup),
                    icon: const Icon(Icons.lock_outline_rounded),
                  ),
                ],
              ),
            ),
        ],
      ],
    );
  }



  Future<String?> _requestBackupPassword(
    BuildContext context, {
    required String title,
    required String actionLabel,
  }) async {
    final controller = TextEditingController();
    var valid = false;
    final result = await showDialog<String>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(title),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Use at least 10 characters. Keep this password safe; it cannot be recovered.',
              ),
              const SizedBox(height: 12),
              TextField(
                controller: controller,
                autofocus: true,
                obscureText: true,
                onChanged: (value) => setDialogState(() {
                  valid = value.length >= 10;
                }),
                decoration: const InputDecoration(
                  labelText: 'Backup password',
                  prefixIcon: Icon(Icons.key_rounded),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: valid
                  ? () => Navigator.of(dialogContext).pop(controller.text)
                  : null,
              child: Text(actionLabel),
            ),
          ],
        ),
      ),
    );
    controller.dispose();
    return result;
  }

  Future<void> _promptEncryptedExport(
    BuildContext context,
    GymSettingsViewModel viewModel,
    DatabaseBackupResult backup,
  ) async {
    if (!await requirePasswordReauthentication(
      context,
      action: 'export an encrypted database backup',
    )) return;
    final password = await _requestBackupPassword(
      context,
      title: 'Encrypt backup',
      actionLabel: 'Encrypt and share',
    );
    if (password != null && context.mounted) {
      await viewModel.shareEncryptedBackup(backup, password: password);
    }
  }

  Future<void> _confirmEncryptedRestore(
    BuildContext context,
    GymSettingsViewModel viewModel,
  ) async {
    if (!await requirePasswordReauthentication(
      context,
      action: 'restore an encrypted database backup',
    )) return;
    final password = await _requestBackupPassword(
      context,
      title: 'Restore encrypted backup',
      actionLabel: 'Choose backup',
    );
    if (password != null && context.mounted) {
      await viewModel.selectAndStageEncryptedRestore(password: password);
    }
  }

  Future<void> _confirmRestore(
    BuildContext context,
    GymSettingsViewModel viewModel,
  ) async {
    if (!await requirePasswordReauthentication(
      context,
      action: 'restore the gym database',
    )) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Stage database restore?'),
        content: const Text(
          'Choose both a .sqlite backup and its matching .sqlite.json file. '
          'The app will create a safety backup first. The selected database '
          'will replace current data only after you fully close and reopen the app.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Continue'),
          ),
        ],
      ),
    );
    if (confirmed == true && context.mounted) {
      await viewModel.selectAndStageRestore();
    }
  }
  Widget _field({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    bool required = false,
    int maxLines = 1,
    TextInputType? keyboardType,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: TextFormField(
        controller: controller,
        keyboardType: keyboardType,
        maxLines: maxLines,
        textCapitalization: label == 'Currency code (e.g. PKR)'
            ? TextCapitalization.characters
            : TextCapitalization.sentences,
        decoration: InputDecoration(labelText: label, prefixIcon: Icon(icon)),
        validator: required
            ? (value) => value == null || value.trim().isEmpty
                  ? 'This field is required'
                  : null
            : null,
      ),
    );
  }

  @override
  GymSettingsViewModel viewModelBuilder(BuildContext context) =>
      GymSettingsViewModel();

  @override
  void onViewModelReady(GymSettingsViewModel viewModel) {
    viewModel.initialise();
    super.onViewModelReady(viewModel);
  }
}

class _SettingsBackdrop extends StatelessWidget {
  const _SettingsBackdrop();

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Positioned.fill(
      child: DecoratedBox(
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
      ),
    );
  }
}
