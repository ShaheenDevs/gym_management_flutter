import 'package:gym_management_flutter/auth/role_permissions.dart';

class AuthenticatedUser {
  const AuthenticatedUser({
    required this.id,
    required this.username,
    required this.displayName,
    required this.role,
  });

  final int id;
  final String username;
  final String displayName;
  final UserRole role;
}

class AuthSessionService {
  AuthenticatedUser? _currentUser;

  AuthenticatedUser? get currentUser => _currentUser;

  bool get isAuthenticated => _currentUser != null;

  bool can(AppPermission permission) {
    final user = _currentUser;
    return user != null && RolePermissions.allows(user.role, permission);
  }

  void start(AuthenticatedUser user) {
    _currentUser = user;
  }

  void end() {
    _currentUser = null;
  }
}
