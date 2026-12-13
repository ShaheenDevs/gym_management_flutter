import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:gym_management_flutter/app/app.locator.dart';
import 'package:gym_management_flutter/auth/auth_session_service.dart';
import '../../common/reauthenticate_dialog.dart';
import 'package:stacked/stacked.dart';
import '../../../auth/role_permissions.dart';

import '../../common/app_theme.dart';
import 'users_viewmodel.dart';

class UsersView extends StackedView<UsersViewModel> {
  const UsersView({super.key});

  @override
  Widget builder(
    BuildContext context,
    UsersViewModel viewModel,
    Widget? child,
  ) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: const Text(
          'User Management',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
      body: Stack(
        children: [
          const _UsersBackdrop(),
          SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 720),
                child: ListView(
                  padding: const EdgeInsets.all(20),
                  children: [
                    _GlassCard(
                      dark: dark,
                      child: Form(
                        key: viewModel.formKey,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'CREATE STAFF ACCOUNT',
                              style: Theme.of(context).textTheme.labelLarge
                                  ?.copyWith(
                                    color: dark
                                        ? Colors.white70
                                        : AppTheme.mutedInk,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 1.1,
                                  ),
                            ),
                            const SizedBox(height: 16),
                            _field(
                              controller: viewModel.displayNameController,
                              label: 'Full name',
                              validator: (value) =>
                                  value == null || value.trim().isEmpty
                                  ? 'Enter a name'
                                  : null,
                            ),
                            _field(
                              controller: viewModel.usernameController,
                              label: 'Username',
                              validator: (value) =>
                                  value == null || value.trim().length < 3
                                  ? 'Use at least 3 characters'
                                  : null,
                            ),
                            _field(
                              controller: viewModel.emailController,
                              label: 'Email (optional)',
                              validator: (value) {
                                final email = value?.trim() ?? '';
                                if (email.isEmpty) return null;
                                return RegExp(
                                      r'^[^\s@]+@[^\s@]+\.[^\s@]+$',
                                    ).hasMatch(email)
                                    ? null
                                    : 'Enter a valid email address';
                              },
                            ),
                            _field(
                              controller: viewModel.passwordController,
                              label: 'Temporary password (8+ characters)',
                              obscure: true,
                              validator: (value) =>
                                  value == null || value.length < 8
                                  ? 'Use at least 8 characters'
                                  : null,
                            ),
                            DropdownButtonFormField<UserRole>(
                              initialValue: viewModel.selectedRole,
                              decoration: const InputDecoration(
                                labelText: 'Role',
                                prefixIcon: Icon(Icons.admin_panel_settings),
                              ),
                              items: const [
                                DropdownMenuItem(
                                  value: UserRole.manager,
                                  child: Text('Manager'),
                                ),
                                DropdownMenuItem(
                                  value: UserRole.staff,
                                  child: Text('Staff'),
                                ),
                              ],
                              onChanged: viewModel.setRole,
                            ),
                            const SizedBox(height: 16),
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
                              const SizedBox(height: 10),
                            ],
                            SizedBox(
                              width: double.infinity,
                              child: FilledButton.icon(
                                onPressed: viewModel.isBusy
                                    ? null
                                    : viewModel.createAccount,
                                icon: const Icon(
                                  Icons.person_add_alt_1_rounded,
                                ),
                                label: const Text('Create account'),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 18),
                    Text(
                      'EXISTING ACCOUNTS',
                      style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        color: dark ? Colors.white70 : AppTheme.mutedInk,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.1,
                      ),
                    ),
                    const SizedBox(height: 10),
                    if (viewModel.isBusy && viewModel.accounts.isEmpty)
                      const Center(
                        child: Padding(
                          padding: EdgeInsets.all(24),
                          child: CircularProgressIndicator(),
                        ),
                      )
                    else if (viewModel.accounts.isEmpty)
                      _GlassCard(
                        dark: dark,
                        child: const Text('No user accounts found.'),
                      )
                    else
                      ...viewModel.accounts.map(
                        (account) => Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: _GlassCard(
                            dark: dark,
                            child: Row(
                              children: [
                                CircleAvatar(
                                  backgroundColor: AppTheme.lavender,
                                  child: Text(
                                    account.displayName.isEmpty
                                        ? '?'
                                        : account.displayName[0].toUpperCase(),
                                    style: const TextStyle(color: Colors.white),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        account.displayName,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                      Text('@${account.username}'),
                                      Text(
                                        account.email ?? 'No email assigned',
                                      ),
                                    ],
                                  ),
                                ),
                                IconButton(
                                  tooltip: 'Edit account email',
                                  onPressed: viewModel.isBusy
                                      ? null
                                      : () async {
                                          final controller =
                                              TextEditingController(
                                                text: account.email ?? '',
                                              );
                                          final email = await showDialog<String>(
                                            context: context,
                                            builder: (dialogContext) =>
                                                AlertDialog(
                                                  title: const Text(
                                                    'Account email',
                                                  ),
                                                  content: TextField(
                                                    controller: controller,
                                                    keyboardType: TextInputType
                                                        .emailAddress,
                                                    decoration:
                                                        const InputDecoration(
                                                          labelText:
                                                              'Email address',
                                                        ),
                                                  ),
                                                  actions: [
                                                    TextButton(
                                                      onPressed: () =>
                                                          Navigator.pop(
                                                            dialogContext,
                                                          ),
                                                      child: const Text(
                                                        'Cancel',
                                                      ),
                                                    ),
                                                    FilledButton(
                                                      onPressed: () =>
                                                          Navigator.pop(
                                                            dialogContext,
                                                            controller.text,
                                                          ),
                                                      child: const Text('Save'),
                                                    ),
                                                  ],
                                                ),
                                          );
                                          controller.dispose();
                                          if (email != null) {
                                            await viewModel.updateEmail(
                                              account.id,
                                              email,
                                            );
                                          }
                                        },
                                  icon: const Icon(Icons.edit_outlined),
                                ),
                                IconButton(
                                  tooltip: 'Reset account password',
                                  onPressed:
                                      viewModel.isBusy ||
                                          account.id ==
                                              locator<AuthSessionService>()
                                                  .currentUser
                                                  ?.id
                                      ? null
                                      : () async {
                                          final controller =
                                              TextEditingController();
                                          final password = await showDialog<String>(
                                            context: context,
                                            builder: (dialogContext) => AlertDialog(
                                              title: Text(
                                                'Reset password for ${account.displayName}',
                                              ),
                                              content: TextField(
                                                controller: controller,
                                                obscureText: true,
                                                decoration: const InputDecoration(
                                                  labelText:
                                                      'Temporary password (8+ characters)',
                                                ),
                                              ),
                                              actions: [
                                                TextButton(
                                                  onPressed: () =>
                                                      Navigator.pop(
                                                        dialogContext,
                                                      ),
                                                  child: const Text('Cancel'),
                                                ),
                                                FilledButton(
                                                  onPressed: () =>
                                                      Navigator.pop(
                                                        dialogContext,
                                                        controller.text,
                                                      ),
                                                  child: const Text(
                                                    'Reset password',
                                                  ),
                                                ),
                                              ],
                                            ),
                                          );
                                          controller.dispose();
                                          if (password != null &&
                                              password.isNotEmpty &&
                                              context.mounted) {
                                            if (await requirePasswordReauthentication(
                                              context,
                                              action:
                                                  'reset ${account.displayName}\'s password',
                                            )) {
                                              await viewModel.resetPassword(
                                                account.id,
                                                password,
                                              );
                                            }
                                          }
                                        },
                                  icon: const Icon(Icons.lock_reset_outlined),
                                ),
                                IconButton(
                                  tooltip: account.isActive
                                      ? 'Deactivate account'
                                      : 'Activate account',
                                  onPressed: viewModel.isBusy
                                      ? null
                                      : () async {
                                          final action = account.isActive
                                              ? 'deactivate ${account.displayName}\'s account'
                                              : 'activate ${account.displayName}\'s account';
                                          if (await requirePasswordReauthentication(
                                            context,
                                            action: action,
                                          )) {
                                            await viewModel.setAccountActive(
                                              account.id,
                                              !account.isActive,
                                            );
                                          }
                                        },
                                  icon: Icon(
                                    account.isActive
                                        ? Icons.person_off_outlined
                                        : Icons.person_outline_rounded,
                                  ),
                                ),
                                Chip(label: Text(account.role.name)),
                                if (!account.isActive)
                                  const Padding(
                                    padding: EdgeInsets.only(left: 6),
                                    child: Icon(Icons.block, size: 18),
                                  ),
                              ],
                            ),
                          ),
                        ),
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

  Widget _field({
    required TextEditingController controller,
    required String label,
    String? Function(String?)? validator,
    bool obscure = false,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 13),
      child: TextFormField(
        controller: controller,
        obscureText: obscure,
        autocorrect: false,
        decoration: InputDecoration(labelText: label),
        validator: validator,
      ),
    );
  }

  @override
  UsersViewModel viewModelBuilder(BuildContext context) => UsersViewModel();

  @override
  void onViewModelReady(UsersViewModel viewModel) {
    viewModel.initialise();
    super.onViewModelReady(viewModel);
  }
}

class _GlassCard extends StatelessWidget {
  const _GlassCard({required this.dark, required this.child});

  final bool dark;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
        child: Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: dark
                ? const Color(0xFF302B49).withValues(alpha: 0.76)
                : Colors.white.withValues(alpha: 0.62),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: Colors.white.withValues(alpha: 0.72)),
          ),
          child: child,
        ),
      ),
    );
  }
}

class _UsersBackdrop extends StatelessWidget {
  const _UsersBackdrop();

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
