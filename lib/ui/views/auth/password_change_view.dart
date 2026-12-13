import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:gym_management_flutter/app/app.locator.dart';
import 'package:gym_management_flutter/auth/auth_repository.dart';
import 'package:gym_management_flutter/auth/auth_session_service.dart';
import 'package:gym_management_flutter/database/app_database.dart';

import '../../common/app_theme.dart';
import '../dashboard/dashboard_view.dart';
import 'auth_gate_view.dart';

class PasswordChangeView extends StatefulWidget {
  const PasswordChangeView({super.key, this.forced = false});

  final bool forced;

  @override
  State<PasswordChangeView> createState() => _PasswordChangeViewState();
}

class _PasswordChangeViewState extends State<PasswordChangeView> {
  final _formKey = GlobalKey<FormState>();
  final _currentController = TextEditingController();
  final _newController = TextEditingController();
  final _confirmController = TextEditingController();
  bool _busy = false;
  String? _error;
  String? _success;

  AuthSessionService get _session => locator<AuthSessionService>();
  AuthRepository get _repository => AuthRepository(locator<AppDatabase>());

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final user = _session.currentUser;
    if (user == null) {
      setState(
        () => _error = 'Your session has expired. Please sign in again.',
      );
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
      _success = null;
    });
    try {
      await _repository.changeOwnPassword(
        actor: user,
        currentPassword: _currentController.text,
        newPassword: _newController.text,
      );
      _session.start(
        AuthenticatedUser(
          id: user.id,
          username: user.username,
          displayName: user.displayName,
          role: user.role,
          mustChangePassword: false,
        ),
      );
      if (!mounted) return;
      if (widget.forced) {
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute<void>(builder: (_) => const DashboardView()),
          (route) => false,
        );
      } else {
        Navigator.of(context).pop();
      }
    } on ArgumentError catch (error) {
      setState(() => _error = error.message.toString());
    } on StateError catch (error) {
      setState(() => _error = error.message);
    } catch (_) {
      setState(
        () => _error = 'Password could not be changed. Please try again.',
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _signOut() async {
    await _repository.logout();
    _session.end();
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute<void>(builder: (_) => const AuthGateView()),
      (route) => false,
    );
  }

  @override
  void dispose() {
    _currentController.dispose();
    _newController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return PopScope(
      canPop: !widget.forced,
      child: Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: !widget.forced,
          title: const Text('Change Password'),
          actions: [
            if (widget.forced)
              IconButton(
                tooltip: 'Sign out',
                onPressed: _busy ? null : _signOut,
                icon: const Icon(Icons.logout_rounded),
              ),
          ],
        ),
        body: Stack(
          children: [
            Positioned.fill(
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
            ),
            SafeArea(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 480),
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(22),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(28),
                      child: BackdropFilter(
                        filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
                        child: Container(
                          padding: const EdgeInsets.all(24),
                          decoration: BoxDecoration(
                            color: dark
                                ? const Color(
                                    0xFF302B49,
                                  ).withValues(alpha: 0.82)
                                : Colors.white.withValues(alpha: 0.72),
                            borderRadius: BorderRadius.circular(28),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.7),
                            ),
                          ),
                          child: Form(
                            key: _formKey,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Icon(
                                  Icons.shield_outlined,
                                  size: 42,
                                  color: AppTheme.lavender,
                                ),
                                const SizedBox(height: 16),
                                Text(
                                  widget.forced
                                      ? 'Set a new password to continue'
                                      : 'Update your account password',
                                  style: Theme.of(context).textTheme.titleLarge
                                      ?.copyWith(fontWeight: FontWeight.w800),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  widget.forced
                                      ? 'Your administrator issued a temporary password. Replace it with a private password now.'
                                      : 'Enter your current password, then choose a new password with at least 8 characters.',
                                  style: Theme.of(context).textTheme.bodyMedium,
                                ),
                                const SizedBox(height: 22),
                                _passwordField(
                                  _currentController,
                                  'Current password',
                                ),
                                _passwordField(
                                  _newController,
                                  'New password (8+ characters)',
                                  validator: (value) =>
                                      value == null || value.length < 8
                                      ? 'Use at least 8 characters'
                                      : null,
                                ),
                                _passwordField(
                                  _confirmController,
                                  'Confirm new password',
                                  validator: (value) =>
                                      value != _newController.text
                                      ? 'Passwords do not match'
                                      : null,
                                ),
                                if (_error != null) ...[
                                  const SizedBox(height: 8),
                                  Text(
                                    _error!,
                                    style: TextStyle(
                                      color: Theme.of(
                                        context,
                                      ).colorScheme.error,
                                    ),
                                  ),
                                ],
                                if (_success != null) ...[
                                  const SizedBox(height: 8),
                                  Text(
                                    _success!,
                                    style: const TextStyle(
                                      color: Color(0xFF23845E),
                                    ),
                                  ),
                                ],
                                const SizedBox(height: 12),
                                SizedBox(
                                  width: double.infinity,
                                  child: FilledButton.icon(
                                    onPressed: _busy ? null : _save,
                                    icon: _busy
                                        ? const SizedBox(
                                            width: 18,
                                            height: 18,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                            ),
                                          )
                                        : const Icon(Icons.lock_reset_rounded),
                                    label: Text(
                                      _busy ? 'Saving…' : 'Save new password',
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
      ),
    );
  }

  Widget _passwordField(
    TextEditingController controller,
    String label, {
    String? Function(String?)? validator,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: TextFormField(
        controller: controller,
        obscureText: true,
        autocorrect: false,
        enableSuggestions: false,
        decoration: InputDecoration(
          labelText: label,
          prefixIcon: const Icon(Icons.lock_outline_rounded),
        ),
        validator:
            validator ??
            (value) => value == null || value.isEmpty
                ? 'This field is required'
                : null,
      ),
    );
  }
}
