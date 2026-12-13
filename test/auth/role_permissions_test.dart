import 'package:flutter_test/flutter_test.dart';
import 'package:gym_management_flutter/auth/role_permissions.dart';

void main() {
  group('RolePermissions', () {
    test('administrator can access every application permission', () {
      for (final permission in AppPermission.values) {
        expect(
          RolePermissions.allows(UserRole.admin, permission),
          isTrue,
          reason: 'Administrator should have $permission',
        );
      }
    });

    test(
      'manager has operational access but cannot manage settings or users',
      () {
        const managerPermissions = {
          AppPermission.viewDashboard,
          AppPermission.manageMembers,
          AppPermission.manageMembershipPlans,
          AppPermission.managePayments,
          AppPermission.markAttendance,
          AppPermission.viewReports,
          AppPermission.manageFitnessPlans,
          AppPermission.manageBusinessFinance,
          AppPermission.manageInventory,
          AppPermission.manageEquipment,
          AppPermission.manageNotifications,
        };

        for (final permission in AppPermission.values) {
          expect(
            RolePermissions.allows(UserRole.manager, permission),
            managerPermissions.contains(permission),
            reason: 'Unexpected manager permission result for $permission',
          );
        }
      },
    );

    test('staff can view dashboard and mark attendance only', () {
      for (final permission in AppPermission.values) {
        final expected =
            permission == AppPermission.viewDashboard ||
            permission == AppPermission.markAttendance;
        expect(
          RolePermissions.allows(UserRole.staff, permission),
          expected,
          reason: 'Unexpected staff permission result for $permission',
        );
      }
    });

    test('unknown stored role safely falls back to staff', () {
      expect(RolePermissions.parse('unknown-role'), UserRole.staff);
      expect(RolePermissions.parse('admin'), UserRole.admin);
      expect(RolePermissions.parse('manager'), UserRole.manager);
      expect(RolePermissions.parse('staff'), UserRole.staff);
    });
  });
}
