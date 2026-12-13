import 'package:gym_management_flutter/app/app.locator.dart';
import 'package:gym_management_flutter/auth/auth_repository.dart';
import 'package:gym_management_flutter/auth/auth_session_service.dart';
import 'package:gym_management_flutter/database/app_database.dart';
import 'package:stacked/stacked.dart';

class StartupViewModel extends BaseViewModel {
  StartupViewModel()
    : _repository = AuthRepository(locator<AppDatabase>()),
      _session = locator<AuthSessionService>();

  final AuthRepository _repository;
  final AuthSessionService _session;

  bool get mustChangePassword =>
      _session.currentUser?.mustChangePassword ?? false;

  bool ready = false;
  bool _redirected = false;

  Future<void> initialise() async {
    try {
      final user = await _repository.restoreSession();
      if (user != null) _session.start(user);
    } finally {
      ready = true;
      notifyListeners();
    }
  }

  bool takeDashboardRedirect() {
    if (!ready || !_session.isAuthenticated || _redirected) return false;
    _redirected = true;
    return true;
  }
}
