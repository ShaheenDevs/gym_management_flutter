import 'package:flutter/material.dart';
import 'package:gym_management_flutter/app/app.locator.dart';
import 'package:gym_management_flutter/auth/auth_repository.dart';
import 'package:gym_management_flutter/auth/auth_session_service.dart';
import 'package:gym_management_flutter/database/app_database.dart';
import 'package:stacked/stacked.dart';

class AuthGateViewModel extends BaseViewModel {
  AuthGateViewModel()
    : _repository = AuthRepository(locator<AppDatabase>()),
      _session = locator<AuthSessionService>();

  final AuthRepository _repository;
  final AuthSessionService _session;

  final formKey = GlobalKey<FormState>();
  final usernameController = TextEditingController();
  final displayNameController = TextEditingController();
  final emailController = TextEditingController();
  final passwordController = TextEditingController();
  final confirmPasswordController = TextEditingController();

  bool get mustChangePassword =>
      _session.currentUser?.mustChangePassword ?? false;

  bool isSetup = false;
  bool initialized = false;
  String? errorMessage;

  Future<void> initialise() async {
    setBusy(true);
    try {
      isSetup = !(await _repository.hasAccounts());
      initialized = true;
    } catch (_) {
      errorMessage = 'Local account storage could not be opened.';
    } finally {
      setBusy(false);
    }
  }

  Future<bool> submit() async {
    if (!(formKey.currentState?.validate() ?? false)) return false;
    setBusy(true);
    errorMessage = null;
    try {
      if (isSetup) {
        if (passwordController.text != confirmPasswordController.text) {
          errorMessage = 'Passwords do not match.';
          return false;
        }
        final user = await _repository.createInitialAdmin(
          username: usernameController.text,
          displayName: displayNameController.text,
          password: passwordController.text,
          email: emailController.text,
        );
        _session.start(user);
      } else {
        final user = await _repository.login(
          username: usernameController.text,
          password: passwordController.text,
        );
        if (user == null) {
          final identifier = usernameController.text.trim();
          final lockout = await _repository.getLoginLockoutRemaining(
            identifier,
          );
          if (lockout != null) {
            final minutes = (lockout.inSeconds / 60).ceil().clamp(1, 15);
            errorMessage =
                'Too many failed attempts. Try again in $minutes minute(s).';
          } else if (identifier.contains('@') &&
              !await _repository.isEmailRegistered(identifier)) {
            errorMessage =
                'This email is not registered. Enter your username or use a registered email.';
          } else {
            errorMessage = 'Username/email or password is incorrect.';
          }
          return false;
        }
        _session.start(user);
      }
      return true;
    } on StateError {
      errorMessage = 'An admin account already exists. Please sign in.';
      isSetup = false;
      return false;
    } on ArgumentError catch (error) {
      errorMessage = error.message.toString();
      return false;
    } catch (_) {
      errorMessage = 'Authentication failed. Please try again.';
      return false;
    } finally {
      setBusy(false);
    }
  }

  @override
  void dispose() {
    usernameController.dispose();
    displayNameController.dispose();
    emailController.dispose();
    passwordController.dispose();
    confirmPasswordController.dispose();
    super.dispose();
  }
}
