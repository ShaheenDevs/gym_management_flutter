import 'package:flutter/material.dart';
import 'package:gym_management_flutter/app/app.locator.dart';
import 'package:gym_management_flutter/auth/auth_repository.dart';
import 'package:gym_management_flutter/auth/auth_session_service.dart';
import 'package:gym_management_flutter/auth/role_permissions.dart';
import 'package:gym_management_flutter/database/app_database.dart';
import 'package:stacked/stacked.dart';

class UsersViewModel extends BaseViewModel {
  UsersViewModel()
    : _repository = AuthRepository(locator<AppDatabase>()),
      _session = locator<AuthSessionService>();

  final AuthRepository _repository;
  final AuthSessionService _session;

  final formKey = GlobalKey<FormState>();
  final usernameController = TextEditingController();
  final displayNameController = TextEditingController();
  final emailController = TextEditingController();
  final passwordController = TextEditingController();

  List<ManagedAccount> accounts = [];
  UserRole selectedRole = UserRole.staff;
  String? feedbackMessage;
  bool saved = false;

  bool get canManageUsers => _session.can(AppPermission.manageUsers);

  Future<void> initialise() async {
    if (!canManageUsers) {
      feedbackMessage = 'Only administrators can manage user accounts.';
      notifyListeners();
      return;
    }
    setBusy(true);
    try {
      accounts = await _repository.listAccounts();
    } catch (_) {
      feedbackMessage = 'User accounts could not be loaded.';
    } finally {
      setBusy(false);
    }
  }

  void setRole(UserRole? role) {
    if (role == null) return;
    selectedRole = role;
    notifyListeners();
  }

  Future<void> createAccount() async {
    if (!canManageUsers) {
      feedbackMessage = 'Only administrators can manage user accounts.';
      notifyListeners();
      return;
    }
    if (!(formKey.currentState?.validate() ?? false)) return;
    final actor = _session.currentUser;
    if (actor == null) return;

    setBusy(true);
    feedbackMessage = null;
    saved = false;
    try {
      await _repository.createAccount(
        actor: actor,
        username: usernameController.text,
        displayName: displayNameController.text,
        password: passwordController.text,
        email: emailController.text,
        role: selectedRole,
      );
      usernameController.clear();
      displayNameController.clear();
      emailController.clear();
      passwordController.clear();
      accounts = await _repository.listAccounts();
      saved = true;
      feedbackMessage = 'User account created successfully.';
    } catch (_) {
      feedbackMessage =
          'Could not create account. Check username and try again.';
    } finally {
      setBusy(false);
    }
  }

  Future<void> setAccountActive(int accountId, bool isActive) async {
    final actor = _session.currentUser;
    if (actor == null || !canManageUsers) {
      feedbackMessage = 'Only administrators can manage user accounts.';
      saved = false;
      notifyListeners();
      return;
    }
    setBusy(true);
    feedbackMessage = null;
    saved = false;
    try {
      await _repository.setAccountActive(
        actor: actor,
        targetAccountId: accountId,
        isActive: isActive,
      );
      accounts = await _repository.listAccounts();
      saved = true;
      feedbackMessage = isActive
          ? 'User account activated.'
          : 'User account deactivated and signed out.';
    } on StateError catch (error) {
      feedbackMessage = error.message;
    } catch (_) {
      feedbackMessage = 'Could not update the user account.';
    } finally {
      setBusy(false);
    }
  }

  Future<void> resetPassword(int accountId, String newPassword) async {
    final actor = _session.currentUser;
    if (actor == null || !canManageUsers) {
      feedbackMessage = 'Only administrators can reset account passwords.';
      saved = false;
      notifyListeners();
      return;
    }
    setBusy(true);
    feedbackMessage = null;
    saved = false;
    try {
      await _repository.resetAccountPassword(
        actor: actor,
        targetAccountId: accountId,
        newPassword: newPassword,
      );
      saved = true;
      feedbackMessage =
          'Password reset. The user must change it at next sign-in.';
    } on ArgumentError catch (error) {
      feedbackMessage = error.message.toString();
    } on StateError catch (error) {
      feedbackMessage = error.message;
    } catch (_) {
      feedbackMessage = 'Could not reset the account password.';
    } finally {
      setBusy(false);
    }
  }

  Future<void> updateEmail(int accountId, String email) async {
    final actor = _session.currentUser;
    if (actor == null || !canManageUsers) {
      feedbackMessage = 'Only administrators can manage account emails.';
      saved = false;
      notifyListeners();
      return;
    }
    setBusy(true);
    feedbackMessage = null;
    saved = false;
    try {
      await _repository.updateAccountEmail(
        actor: actor,
        targetAccountId: accountId,
        email: email,
      );
      accounts = await _repository.listAccounts();
      saved = true;
      feedbackMessage = 'Account email updated successfully.';
    } on ArgumentError catch (error) {
      feedbackMessage = error.message.toString();
    } catch (_) {
      feedbackMessage = 'Could not update account email.';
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
    super.dispose();
  }
}
