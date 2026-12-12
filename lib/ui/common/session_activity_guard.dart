import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:gym_management_flutter/app/app.locator.dart';
import 'package:gym_management_flutter/auth/auth_repository.dart';
import 'package:gym_management_flutter/auth/auth_session_service.dart';
import 'package:gym_management_flutter/database/app_database.dart';
import 'package:gym_management_flutter/repositories/gym_settings_repository.dart';
import 'package:gym_management_flutter/ui/views/auth/auth_gate_view.dart';
import 'package:stacked_services/stacked_services.dart';

class SessionActivityGuard extends StatefulWidget {
  const SessionActivityGuard({required this.child, super.key});

  final Widget child;

  @override
  State<SessionActivityGuard> createState() => _SessionActivityGuardState();
}

class _SessionActivityGuardState extends State<SessionActivityGuard>
    with WidgetsBindingObserver {
  final _session = locator<AuthSessionService>();
  Timer? _inactivityTimer;
  bool _locking = false;
  int _scheduleGeneration = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _session.addListener(_onSessionChanged);
    _scheduleLock();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _session.removeListener(_onSessionChanged);
    _inactivityTimer?.cancel();
    super.dispose();
  }

  void _onSessionChanged() {
    if (_session.isAuthenticated) {
      _scheduleLock();
    } else {
      _scheduleGeneration++;
      _inactivityTimer?.cancel();
      _inactivityTimer = null;
    }
  }

  Future<void> _scheduleLock() async {
    _inactivityTimer?.cancel();
    final generation = ++_scheduleGeneration;
    if (!_session.isAuthenticated || _locking) return;
    var timeoutMinutes = 5;
    try {
      final settings = await GymSettingsRepository(locator<AppDatabase>()).getSettings();
      timeoutMinutes = settings?.sessionTimeoutMinutes ?? 5;
    } catch (error) {
      debugPrint('Could not load session timeout setting: $error');
    }
    if (!mounted || generation != _scheduleGeneration || !_session.isAuthenticated || _locking) return;
    _inactivityTimer = Timer(Duration(minutes: timeoutMinutes.clamp(1, 60)), _lockSession);
  }

  void _recordActivity() {
    if (_session.isAuthenticated) _scheduleLock();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      _lockSession();
    } else if (state == AppLifecycleState.resumed) {
      _recordActivity();
    }
  }

  Future<void> _lockSession() async {
    final user = _session.currentUser;
    if (user == null || _locking) return;
    _locking = true;
    _inactivityTimer?.cancel();
    try {
      await AuthRepository(locator<AppDatabase>()).lockSession(actor: user);
    } catch (error) {
      debugPrint('Could not persist the locked session: $error');
    }
    _session.end();
    final navigator = StackedService.navigatorKey.currentState;
    navigator?.pushAndRemoveUntil<void>(
      MaterialPageRoute<void>(builder: (_) => const AuthGateView()),
      (route) => false,
    );
    _locking = false;
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (_) => _recordActivity(),
      onPointerMove: (_) => _recordActivity(),
      onPointerSignal: (_) => _recordActivity(),
      child: Focus(
        onKeyEvent: (node, event) {
          if (event is KeyDownEvent) _recordActivity();
          return KeyEventResult.ignored;
        },
        child: widget.child,
      ),
    );
  }
}
