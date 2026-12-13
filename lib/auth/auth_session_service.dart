import 'package:flutter/foundation.dart';
import 'package:gym_management_flutter/auth/role_permissions.dart';

class AuthenticatedUser {
  const AuthenticatedUser({
    required this.id,
    required this.username,
    required this.displayName,
    required this.role,
    this.mustChangePassword = false,
  });

  final int id;
  final String username;
  final String displayName;
  final UserRole role;
  final bool mustChangePassword;
}

class AuthSessionService extends ChangeNotifier {
  AuthenticatedUser? _currentUser;

  AuthenticatedUser? get currentUser => _currentUser;

  bool get isAuthenticated => _currentUser != null;

  bool can(AppPermission permission) {
    final user = _currentUser;
    return user != null && RolePermissions.allows(user.role, permission);
  }

  void start(AuthenticatedUser user) {
    _currentUser = user;
    notifyListeners();
  }

  void end() {
    if (_currentUser == null) return;
    _currentUser = null;
    notifyListeners();
  }
}
