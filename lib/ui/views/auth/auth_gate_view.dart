import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';

import '../../common/app_theme.dart';
import '../dashboard/dashboard_view.dart';
import 'auth_gate_viewmodel.dart';

class AuthGateView extends StackedView<AuthGateViewModel> {
  const AuthGateView({super.key});

  @override
  Widget builder(
    BuildContext context,
    AuthGateViewModel viewModel,
    Widget? child,
  ) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      body: Stack(
        children: [
          const _AuthBackdrop(),
          SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 500),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(22),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(30),
                    child: BackdropFilter(
                      filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
                      child: Container(
                        padding: const EdgeInsets.all(24),
                        decoration: BoxDecoration(
                          color: dark
                              ? const Color(0xFF302B49).withValues(alpha: 0.78)
                              : Colors.white.withValues(alpha: 0.62),
                          borderRadius: BorderRadius.circular(30),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.74),
                          ),
                        ),
                        child: viewModel.isBusy && !viewModel.initialized
                            ? const Padding(
                                padding: EdgeInsets.all(32),
                                child: Center(
                                  child: CircularProgressIndicator(),
                                ),
                              )
                            : Form(
                                key: viewModel.formKey,
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Icon(
                                      Icons.fitness_center_rounded,
                                      size: 42,
                                      color: AppTheme.lavender,
                                    ),
                                    const SizedBox(height: 18),
                                    Text(
                                      viewModel.isSetup
                                          ? 'Set up your gym admin'
                                          : 'Welcome back',
                                      style: Theme.of(context)
                                          .textTheme
                                          .headlineSmall
                                          ?.copyWith(
                                            fontWeight: FontWeight.w900,
                                            color: dark
                                                ? Colors.white
                                                : AppTheme.ink,
                                          ),
                                    ),
                                    const SizedBox(height: 8),
                                    Text(
                                      viewModel.isSetup
                                          ? 'Create the first administrator account. '
                                                'This account controls gym settings '
                                                'and staff access.'
                                          : 'Sign in to access your gym dashboard. '
                                                'Your account stays signed in on this device until you sign out.',
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodyMedium
                                          ?.copyWith(
                                            color: dark
                                                ? Colors.white70
                                                : AppTheme.mutedInk,
                                          ),
                                    ),
                                    const SizedBox(height: 22),
                                    _input(
                                      controller: viewModel.usernameController,
                                      label: viewModel.isSetup ? 'Username' : 'Username or email',
                                      icon: Icons.person_outline_rounded,
                                      validator: (value) =>
                                          value == null ||
                                              value.trim().length < 3
                                          ? 'Enter at least 3 characters'
                                          : null,
                                    ),
                                    if (viewModel.isSetup)
                                      _input(
                                        controller: viewModel.emailController,
                                        label: 'Email (optional)',
                                        icon: Icons.email_outlined,
                                        validator: (value) {
                                          final email = value?.trim() ?? '';
                                          if (email.isEmpty) return null;
                                          return RegExp(r'^[^\\s@]+@[^\\s@]+\\.[^\\s@]+
                                        label: 'Your name',
                                        icon: Icons.badge_outlined,
                                        validator: (value) =>
                                            value == null ||
                                                value.trim().isEmpty
                                            ? 'Enter your name'
                                            : null,
                                      ),
                                    _input(
                                      controller: viewModel.passwordController,
                                      label: 'Password',
                                      icon: Icons.lock_outline_rounded,
                                      obscure: true,
                                      validator: (value) =>
                                          value == null || value.length < 8
                                          ? 'Use at least 8 characters'
                                          : null,
                                    ),
                                    if (viewModel.isSetup)
                                      _input(
                                        controller:
                                            viewModel.confirmPasswordController,
                                        label: 'Confirm password',
                                        icon: Icons.lock_reset_rounded,
                                        obscure: true,
                                        validator: (value) =>
                                            value == null || value.isEmpty
                                            ? 'Confirm your password'
                                            : null,
                                      ),
                                    if (viewModel.errorMessage != null) ...[
                                      const SizedBox(height: 4),
                                      Text(
                                        viewModel.errorMessage!,
                                        style: TextStyle(
                                          color: Theme.of(
                                            context,
                                          ).colorScheme.error,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ],
                                    const SizedBox(height: 18),
                                    SizedBox(
                                      width: double.infinity,
                                      child: FilledButton.icon(
                                        onPressed: viewModel.isBusy
                                            ? null
                                            : () async {
                                                final success = await viewModel
                                                    .submit();
                                                if (success &&
                                                    context.mounted) {
                                                  Navigator.of(
                                                    context,
                                                  ).pushReplacement(
                                                    MaterialPageRoute<void>(
                                                      builder: (_) =>
                                                          const DashboardView(),
                                                    ),
                                                  );
                                                }
                                              },
                                        icon: viewModel.isBusy
                                            ? const SizedBox(
                                                width: 18,
                                                height: 18,
                                                child:
                                                    CircularProgressIndicator(
                                                      strokeWidth: 2,
                                                    ),
                                              )
                                            : Icon(
                                                viewModel.isSetup
                                                    ? Icons
                                                          .admin_panel_settings_rounded
                                                    : Icons.login_rounded,
                                              ),
                                        label: Text(
                                          viewModel.isSetup
                                              ? 'Create admin account'
                                              : 'Sign in',
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 12),
                                    Center(
                                      child: Text(
                                        'Offline authentication • Local device only',
                                        style: Theme.of(context)
                                            .textTheme
                                            .labelSmall
                                            ?.copyWith(
                                              color: dark
                                                  ? Colors.white60
                                                  : AppTheme.mutedInk,
                                            ),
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

  Widget _input({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    String? Function(String?)? validator,
    bool obscure = false,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: TextFormField(
        controller: controller,
        obscureText: obscure,
        autocorrect: false,
        enableSuggestions: !obscure,
        decoration: InputDecoration(labelText: label, prefixIcon: Icon(icon)),
        validator: validator,
      ),
    );
  }

  @override
  AuthGateViewModel viewModelBuilder(BuildContext context) =>
      AuthGateViewModel();

  @override
  void onViewModelReady(AuthGateViewModel viewModel) {
    viewModel.initialise();
    super.onViewModelReady(viewModel);
  }
}

class _AuthBackdrop extends StatelessWidget {
  const _AuthBackdrop();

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
)
                                                  .hasMatch(email)
                                              ? null
                                              : 'Enter a valid email address';
                                        },
                                      ),
                                    if (viewModel.isSetup)
                                      _input(
                                        controller:
                                            viewModel.displayNameController,
                                        label: 'Your name',
                                        icon: Icons.badge_outlined,
                                        validator: (value) =>
                                            value == null ||
                                                value.trim().isEmpty
                                            ? 'Enter your name'
                                            : null,
                                      ),
                                    _input(
                                      controller: viewModel.passwordController,
                                      label: 'Password',
                                      icon: Icons.lock_outline_rounded,
                                      obscure: true,
                                      validator: (value) =>
                                          value == null || value.length < 8
                                          ? 'Use at least 8 characters'
                                          : null,
                                    ),
                                    if (viewModel.isSetup)
                                      _input(
                                        controller:
                                            viewModel.confirmPasswordController,
                                        label: 'Confirm password',
                                        icon: Icons.lock_reset_rounded,
                                        obscure: true,
                                        validator: (value) =>
                                            value == null || value.isEmpty
                                            ? 'Confirm your password'
                                            : null,
                                      ),
                                    if (viewModel.errorMessage != null) ...[
                                      const SizedBox(height: 4),
                                      Text(
                                        viewModel.errorMessage!,
                                        style: TextStyle(
                                          color: Theme.of(
                                            context,
                                          ).colorScheme.error,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ],
                                    const SizedBox(height: 18),
                                    SizedBox(
                                      width: double.infinity,
                                      child: FilledButton.icon(
                                        onPressed: viewModel.isBusy
                                            ? null
                                            : () async {
                                                final success = await viewModel
                                                    .submit();
                                                if (success &&
                                                    context.mounted) {
                                                  Navigator.of(
                                                    context,
                                                  ).pushReplacement(
                                                    MaterialPageRoute<void>(
                                                      builder: (_) =>
                                                          const DashboardView(),
                                                    ),
                                                  );
                                                }
                                              },
                                        icon: viewModel.isBusy
                                            ? const SizedBox(
                                                width: 18,
                                                height: 18,
                                                child:
                                                    CircularProgressIndicator(
                                                      strokeWidth: 2,
                                                    ),
                                              )
                                            : Icon(
                                                viewModel.isSetup
                                                    ? Icons
                                                          .admin_panel_settings_rounded
                                                    : Icons.login_rounded,
                                              ),
                                        label: Text(
                                          viewModel.isSetup
                                              ? 'Create admin account'
                                              : 'Sign in',
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 12),
                                    Center(
                                      child: Text(
                                        'Offline authentication • Local device only',
                                        style: Theme.of(context)
                                            .textTheme
                                            .labelSmall
                                            ?.copyWith(
                                              color: dark
                                                  ? Colors.white60
                                                  : AppTheme.mutedInk,
                                            ),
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

  Widget _input({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    String? Function(String?)? validator,
    bool obscure = false,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: TextFormField(
        controller: controller,
        obscureText: obscure,
        autocorrect: false,
        enableSuggestions: !obscure,
        decoration: InputDecoration(labelText: label, prefixIcon: Icon(icon)),
        validator: validator,
      ),
    );
  }

  @override
  AuthGateViewModel viewModelBuilder(BuildContext context) =>
      AuthGateViewModel();

  @override
  void onViewModelReady(AuthGateViewModel viewModel) {
    viewModel.initialise();
    super.onViewModelReady(viewModel);
  }
}

class _AuthBackdrop extends StatelessWidget {
  const _AuthBackdrop();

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
