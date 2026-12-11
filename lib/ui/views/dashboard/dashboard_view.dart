import 'package:flutter/material.dart';
import 'package:gym_management_flutter/app/app.locator.dart';
import 'package:gym_management_flutter/auth/auth_session_service.dart';
import 'package:gym_management_flutter/auth/auth_repository.dart';
import 'package:gym_management_flutter/database/app_database.dart';
import 'package:gym_management_flutter/auth/role_permissions.dart';
import 'package:stacked/stacked.dart';

import '../../common/app_theme.dart';
import '../settings/gym_settings_view.dart';
import '../auth/auth_gate_view.dart';
import 'dashboard_shortcuts.dart';
import 'dashboard_viewmodel.dart';

class DashboardView extends StackedView<DashboardViewModel> {
  const DashboardView({super.key});

  @override
  Widget builder(
    BuildContext context,
    DashboardViewModel viewModel,
    Widget? child,
  ) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final summary = viewModel.summary;
    final session = locator<AuthSessionService>();
    final selectedShortcuts = viewModel.shortcutIds
        .map(
          (id) =>
              dashboardShortcutOptions.firstWhere((option) => option.id == id),
        )
        .where((option) => option.isAvailableFor(session))
        .toList(growable: false);

    void openDestination(Widget destination) {
      Navigator.of(context).pop();
      Navigator.of(context)
          .push<void>(MaterialPageRoute<void>(builder: (_) => destination))
          .whenComplete(viewModel.initialise);
    }

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: const Text(
          'Gym Dashboard',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
      body: Stack(
        children: [
          const _DashboardBackdrop(),
          SafeArea(
            child: RefreshIndicator(
              onRefresh: viewModel.initialise,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 32),
                children: [
                  _WelcomePanel(isDark: isDark),
                  if (viewModel.shortcutErrorMessage != null) ...[
                    const SizedBox(height: 12),
                    _ErrorPanel(
                      message: viewModel.shortcutErrorMessage!,
                      onRetry: viewModel.initialise,
                      isDark: isDark,
                    ),
                  ],
                  const SizedBox(height: 20),
                  Text(
                    'TODAY AT A GLANCE',
                    style: Theme.of(context).textTheme.labelLarge?.copyWith(
                      color: isDark ? Colors.white70 : AppTheme.mutedInk,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.2,
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (viewModel.isBusy && summary == null)
                    const Padding(
                      padding: EdgeInsets.all(36),
                      child: Center(child: CircularProgressIndicator()),
                    )
                  else if (viewModel.errorMessage != null && summary == null)
                    _ErrorPanel(
                      message: viewModel.errorMessage!,
                      onRetry: viewModel.initialise,
                      isDark: isDark,
                    )
                  else if (summary != null) ...[
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final columns = constraints.maxWidth >= 620 ? 2 : 1;
                        return GridView.count(
                          crossAxisCount: columns,
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          crossAxisSpacing: 12,
                          mainAxisSpacing: 12,
                          childAspectRatio: columns == 2 ? 2.25 : 2.8,
                          children: [
                            _MetricCard(
                              title: 'Total members',
                              value: summary.totalMembers.toString(),
                              icon: Icons.groups_rounded,
                              accent: AppTheme.lavender,
                              isDark: isDark,
                            ),
                            _MetricCard(
                              title: 'Active members',
                              value: summary.activeMembers.toString(),
                              icon: Icons.verified_user_rounded,
                              accent: AppTheme.blue,
                              isDark: isDark,
                            ),
                            _MetricCard(
                              title: 'Active subscriptions',
                              value: summary.activeSubscriptions.toString(),
                              icon: Icons.card_membership_rounded,
                              accent: AppTheme.pink,
                              isDark: isDark,
                            ),
                            _MetricCard(
                              title: "Today's check-ins",
                              value: summary.todayAttendance.toString(),
                              icon: Icons.how_to_reg_rounded,
                              accent: const Color(0xFF79C8A8),
                              isDark: isDark,
                            ),
                            _MetricCard(
                              title: "Today's collections",
                              value: _formatCurrency(
                                summary.todayCollectionsMinorUnits,
                              ),
                              icon: Icons.account_balance_wallet_rounded,
                              accent: const Color(0xFFF0B66D),
                              isDark: isDark,
                            ),
                          ],
                        );
                      },
                    ),
                    const SizedBox(height: 18),
                    _OfflineNotice(isDark: isDark),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
      drawer: Drawer(
        child: SafeArea(
          child: ListView(
            padding: EdgeInsets.zero,
            children: [
              DrawerHeader(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: isDark
                        ? const [Color(0xFF332442), Color(0xFF202D4C)]
                        : const [Color(0xFFD9D2FF), Color(0xFFF4D5F0)],
                  ),
                ),
                child: Align(
                  alignment: Alignment.bottomLeft,
                  child: Text(
                    'Gym Dashboard',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
              for (final shortcut in dashboardShortcutOptions.where(
                (option) => option.isAvailableFor(session),
              ))
                ListTile(
                  leading: Icon(shortcut.icon),
                  title: Text(shortcut.label),
                  onTap: () => openDestination(shortcut.buildPage()),
                ),
              const Divider(),
              ListTile(
                leading: const Icon(Icons.tune_rounded),
                title: Text(
                  session.can(AppPermission.manageGymSettings)
                      ? 'Gym settings & shortcuts'
                      : 'Dashboard shortcuts',
                ),
                onTap: () => openDestination(const GymSettingsView()),
              ),
              ListTile(
                leading: const Icon(Icons.refresh_rounded),
                title: const Text('Refresh dashboard'),
                enabled: !viewModel.isBusy,
                onTap: viewModel.isBusy
                    ? null
                    : () {
                        Navigator.of(context).pop();
                        viewModel.initialise();
                      },
              ),
              ListTile(
                leading: const Icon(Icons.logout_rounded),
                title: const Text('Sign out'),
                onTap: () async {
                  Navigator.of(context).pop();
                  await AuthRepository(locator<AppDatabase>()).logout();
                  session.end();
                  if (!context.mounted) return;
                  Navigator.of(context).pushAndRemoveUntil(
                    MaterialPageRoute<void>(
                      builder: (_) => const AuthGateView(),
                    ),
                    (route) => false,
                  );
                },
              ),
            ],
          ),
        ),
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Container(
          height: 68,
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surface,
            border: Border(
              top: BorderSide(
                color: Theme.of(context).dividerColor.withValues(alpha: 0.35),
              ),
            ),
          ),
          child: Row(
            children: [
              for (final shortcut in selectedShortcuts)
                Expanded(
                  child: Tooltip(
                    message: shortcut.label,
                    child: InkWell(
                      onTap: () {
                        Navigator.of(context)
                            .push<void>(
                              MaterialPageRoute<void>(
                                builder: (_) => shortcut.buildPage(),
                              ),
                            )
                            .whenComplete(viewModel.initialise);
                      },
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(shortcut.icon, size: 22),
                          const SizedBox(height: 3),
                          Text(
                            shortcut.label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.labelSmall,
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
    );
  }

  @override
  DashboardViewModel viewModelBuilder(BuildContext context) =>
      DashboardViewModel();

  @override
  void onViewModelReady(DashboardViewModel viewModel) {
    viewModel.initialise();
    super.onViewModelReady(viewModel);
  }
}

String _formatCurrency(int minorUnits) {
  final amount = minorUnits / 100;
  return 'PKR ${amount.toStringAsFixed(2)}';
}

class _DashboardBackdrop extends StatelessWidget {
  const _DashboardBackdrop();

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

class _WelcomePanel extends StatelessWidget {
  const _WelcomePanel({required this.isDark});

  final bool isDark;

  @override
  Widget build(BuildContext context) {
    return _GlassSurface(
      isDark: isDark,
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'YOUR GYM, IN CONTROL',
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    letterSpacing: 1.3,
                    fontWeight: FontWeight.w800,
                    color: isDark ? Colors.white60 : AppTheme.mutedInk,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Welcome back!',
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w900,
                    color: isDark ? Colors.white : AppTheme.ink,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  'Your business overview is stored on this device.',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: isDark ? Colors.white70 : AppTheme.mutedInk,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          const Icon(
            Icons.fitness_center_rounded,
            size: 46,
            color: AppTheme.lavender,
          ),
        ],
      ),
    );
  }
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({
    required this.title,
    required this.value,
    required this.icon,
    required this.accent,
    required this.isDark,
  });

  final String title;
  final String value;
  final IconData icon;
  final Color accent;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    return _GlassSurface(
      isDark: isDark,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
      child: Row(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              gradient: LinearGradient(
                colors: [accent, accent.withValues(alpha: 0.55)],
              ),
            ),
            child: Icon(icon, color: Colors.white),
          ),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w900,
                    color: isDark ? Colors.white : AppTheme.ink,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: isDark ? Colors.white60 : AppTheme.mutedInk,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _GlassSurface extends StatelessWidget {
  const _GlassSurface({
    required this.isDark,
    required this.child,
    this.padding = const EdgeInsets.all(18),
  });

  final bool isDark;
  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: isDark
            ? const Color(0xFF302B49).withValues(alpha: 0.72)
            : Colors.white.withValues(alpha: 0.56),
        borderRadius: BorderRadius.circular(26),
        border: Border.all(
          color: Colors.white.withValues(alpha: isDark ? 0.14 : 0.76),
        ),
        boxShadow: [
          BoxShadow(
            color: AppTheme.ink.withValues(alpha: isDark ? 0.12 : 0.06),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: child,
    );
  }
}

class _OfflineNotice extends StatelessWidget {
  const _OfflineNotice({required this.isDark});

  final bool isDark;

  @override
  Widget build(BuildContext context) {
    return _GlassSurface(
      isDark: isDark,
      child: Row(
        children: [
          const Icon(Icons.cloud_done_rounded, color: Color(0xFF79C8A8)),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              'Offline mode is ready. Dashboard figures are read directly '
              'from your local SQLite database.',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: isDark ? Colors.white70 : AppTheme.mutedInk,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ErrorPanel extends StatelessWidget {
  const _ErrorPanel({
    required this.message,
    required this.onRetry,
    required this.isDark,
  });

  final String message;
  final VoidCallback onRetry;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    return _GlassSurface(
      isDark: isDark,
      child: Column(
        children: [
          const Icon(Icons.error_outline_rounded, size: 36),
          const SizedBox(height: 8),
          Text(message, textAlign: TextAlign.center),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh_rounded),
            label: const Text('Retry'),
          ),
        ],
      ),
    );
  }
}
