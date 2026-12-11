import 'package:flutter/material.dart';
import 'package:gym_management_flutter/auth/auth_session_service.dart';
import 'package:gym_management_flutter/auth/role_permissions.dart';

import '../attendance/attendance_view.dart';
import '../business/business_view.dart';
import '../finance/finance_view.dart';
import '../fitness/fitness_view.dart';
import '../settings/gym_settings_view.dart';
import '../members/members_view.dart';
import '../memberships/membership_plans_view.dart';
import '../operations/operations_view.dart';
import '../staff/staff_view.dart';
import '../auth/users_view.dart';

class DashboardShortcutOption {
  const DashboardShortcutOption({
    required this.id,
    required this.label,
    required this.icon,
    required this.permissions,
    required this.buildPage,
  });

  final String id;
  final String label;
  final IconData icon;
  final List<AppPermission> permissions;
  final Widget Function() buildPage;

  bool isAvailableFor(AuthSessionService session) =>
      permissions.any(session.can);
}

final dashboardShortcutOptions = [
  DashboardShortcutOption(
    id: 'members',
    label: 'Members',
    icon: Icons.groups_rounded,
    permissions: [AppPermission.manageMembers],
    buildPage: () => const MembersView(),
  ),
  DashboardShortcutOption(
    id: 'attendance',
    label: 'Attendance',
    icon: Icons.how_to_reg_rounded,
    permissions: [AppPermission.markAttendance],
    buildPage: () => const AttendanceView(),
  ),
  DashboardShortcutOption(
    id: 'payments',
    label: 'Payments',
    icon: Icons.receipt_long_rounded,
    permissions: [AppPermission.managePayments],
    buildPage: () => const FinanceView(),
  ),
  DashboardShortcutOption(
    id: 'plans',
    label: 'Plans',
    icon: Icons.card_membership_rounded,
    permissions: [AppPermission.manageMembershipPlans],
    buildPage: () => const MembershipPlansView(),
  ),
  DashboardShortcutOption(
    id: 'users',
    label: 'Users',
    icon: Icons.manage_accounts_rounded,
    permissions: [AppPermission.manageUsers],
    buildPage: () => const UsersView(),
  ),
  DashboardShortcutOption(
    id: 'settings',
    label: 'Settings',
    icon: Icons.settings_rounded,
    permissions: [AppPermission.manageGymSettings],
    buildPage: () => const GymSettingsView(),
  ),
  DashboardShortcutOption(
    id: 'staff',
    label: 'Staff',
    icon: Icons.badge_rounded,
    permissions: [AppPermission.manageStaff],
    buildPage: () => const StaffView(),
  ),
  DashboardShortcutOption(
    id: 'fitness',
    label: 'Fitness',
    icon: Icons.fitness_center_rounded,
    permissions: [AppPermission.manageFitnessPlans],
    buildPage: () => const FitnessView(),
  ),
  DashboardShortcutOption(
    id: 'business',
    label: 'Business',
    icon: Icons.inventory_2_rounded,
    permissions: [
      AppPermission.manageBusinessFinance,
      AppPermission.manageInventory,
    ],
    buildPage: () => const BusinessView(),
  ),
  DashboardShortcutOption(
    id: 'operations',
    label: 'Equipment',
    icon: Icons.notifications_active_rounded,
    permissions: [
      AppPermission.manageEquipment,
      AppPermission.manageNotifications,
    ],
    buildPage: () => const OperationsView(),
  ),
];
