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
import '../auth/users_view.dart';
import '../members/members_view.dart';
import '../memberships/membership_plans_view.dart';
import '../finance/finance_view.dart';
import '../attendance/attendance_view.dart';
import '../staff/staff_view.dart';
import '../fitness/fitness_view.dart';
import '../business/business_view.dart';
import '../operations/operations_view.dart';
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

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        // title: const Text(
        //   'Gym Dashboard',
        //   style: TextStyle(fontWeight: FontWeight.w800),
        // ),
        automaticallyImplyActions: false,
        actions: [
          SizedBox(
            height: kToolbarHeight,
            width: MediaQuery.of(context).size.width,
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                mainAxisSize: MainAxisSize.max,
                children: [
                  if (locator<AuthSessionService>().can(
                    AppPermission.manageUsers,
                  ))
                    IconButton(
                      tooltip: 'Manage users',
                      onPressed: () {
                        Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => const UsersView(),
                          ),
                        );
                      },
                      icon: const Icon(Icons.manage_accounts_rounded),
                    ),
                  if (locator<AuthSessionService>().can(
                    AppPermission.manageMembers,
                  ))
                    IconButton(
                      tooltip: 'Members',
                      onPressed: () {
                        Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => const MembersView(),
                          ),
                        );
                      },
                      icon: const Icon(Icons.groups_rounded),
                    ),
                  if (locator<AuthSessionService>().can(
                    AppPermission.manageMembershipPlans,
                  ))
                    IconButton(
                      tooltip: 'Membership plans',
                      onPressed: () {
                        Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => const MembershipPlansView(),
                          ),
                        );
                      },
                      icon: const Icon(Icons.card_membership_rounded),
                    ),
                  if (locator<AuthSessionService>().can(
                    AppPermission.managePayments,
                  ))
                    IconButton(
                      tooltip: 'Subscriptions and payments',
                      onPressed: () {
                        Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => const FinanceView(),
                          ),
                        );
                      },
                      icon: const Icon(Icons.receipt_long_rounded),
                    ),
                  if (locator<AuthSessionService>().can(
                    AppPermission.manageStaff,
                  ))
                    IconButton(
                      tooltip: 'Trainers & staff',
                      onPressed: () {
                        Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => const StaffView(),
                          ),
                        );
                      },
                      icon: const Icon(Icons.badge_rounded),
                    ),
                  if (locator<AuthSessionService>().can(
                    AppPermission.manageFitnessPlans,
                  ))
                    IconButton(
                      tooltip: 'Workout, diet & progress',
                      onPressed: () {
                        Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => const FitnessView(),
                          ),
                        );
                      },
                      icon: const Icon(Icons.fitness_center_rounded),
                    ),
                  if (locator<AuthSessionService>().can(
                        AppPermission.manageBusinessFinance,
                      ) ||
                      locator<AuthSessionService>().can(
                        AppPermission.manageInventory,
                      ))
                    IconButton(
                      tooltip: 'Business finance & inventory',
                      onPressed: () {
                        Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => const BusinessView(),
                          ),
                        );
                      },
                      icon: const Icon(Icons.inventory_2_rounded),
                    ),
                  if (locator<AuthSessionService>().can(
                        AppPermission.manageEquipment,
                      ) ||
                      locator<AuthSessionService>().can(
                        AppPermission.manageNotifications,
                      ))
                    IconButton(
                      tooltip: 'Equipment & reminders',
                      onPressed: () {
                        Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => const OperationsView(),
                          ),
                        );
                      },
                      icon: const Icon(Icons.notifications_active_rounded),
                    ),
                  if (locator<AuthSessionService>().can(
                    AppPermission.markAttendance,
                  ))
                    IconButton(
                      tooltip: 'Attendance',
                      onPressed: () {
                        Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => const AttendanceView(),
                          ),
                        );
                      },
                      icon: const Icon(Icons.how_to_reg_rounded),
                    ),
                  if (locator<AuthSessionService>().can(
                    AppPermission.manageGymSettings,
                  ))
                    IconButton(
                      tooltip: 'Gym settings',
                      onPressed: () {
                        Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => const GymSettingsView(),
                          ),
                        );
                      },
                      icon: const Icon(Icons.settings_rounded),
                    ),
                  IconButton(
                    tooltip: 'Refresh dashboard',
                    onPressed: viewModel.isBusy ? null : viewModel.initialise,
                    icon: const Icon(Icons.refresh_rounded),
                  ),
                  IconButton(
                    tooltip: 'Sign out',
                    onPressed: () async {
                      await AuthRepository(locator<AppDatabase>()).logout();
                      locator<AuthSessionService>().end();
                      Navigator.of(context).pushAndRemoveUntil(
                        MaterialPageRoute<void>(
                          builder: (_) => const AuthGateView(),
                        ),
                        (route) => false,
                      );
                    },
                    icon: const Icon(Icons.logout_rounded),
                  ),
                  const SizedBox(width: 8),
                ],
              ),
            ),
          ),
        ],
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
