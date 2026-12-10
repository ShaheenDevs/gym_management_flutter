enum UserRole { admin, manager, staff }

enum AppPermission {
  viewDashboard,
  manageGymSettings,
  manageUsers,
  manageMembers,
  manageMembershipPlans,
  managePayments,
  markAttendance,
  viewReports,
  manageStaff,
}

class RolePermissions {
  static const Map<UserRole, Set<AppPermission>> _permissions = {
    UserRole.admin: {
      AppPermission.viewDashboard,
      AppPermission.manageGymSettings,
      AppPermission.manageUsers,
      AppPermission.manageMembers,
      AppPermission.manageMembershipPlans,
      AppPermission.managePayments,
      AppPermission.markAttendance,
      AppPermission.viewReports,
      AppPermission.manageStaff,
    },
    UserRole.manager: {
      AppPermission.viewDashboard,
      AppPermission.manageMembers,
      AppPermission.manageMembershipPlans,
      AppPermission.managePayments,
      AppPermission.markAttendance,
      AppPermission.viewReports,
    },
    UserRole.staff: {
      AppPermission.viewDashboard,
      AppPermission.markAttendance,
    },
  };

  static bool allows(UserRole role, AppPermission permission) =>
      _permissions[role]?.contains(permission) ?? false;

  static UserRole parse(String value) => UserRole.values.firstWhere(
        (role) => role.name == value,
        orElse: () => UserRole.staff,
      );
}
