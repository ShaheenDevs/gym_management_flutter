import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:gym_management_flutter/app/app.locator.dart';
import 'package:gym_management_flutter/database/app_database.dart';
import 'package:gym_management_flutter/auth/auth_repository.dart';
import 'package:gym_management_flutter/auth/auth_session_service.dart';
import 'package:gym_management_flutter/auth/role_permissions.dart';
import 'package:gym_management_flutter/repositories/dashboard_shortcut_repository.dart';
import 'package:gym_management_flutter/repositories/gym_settings_repository.dart';
import 'package:gym_management_flutter/services/database_backup_service.dart';
import 'package:share_plus/share_plus.dart';
import 'package:stacked/stacked.dart';

class GymSettingsViewModel extends BaseViewModel {
  GymSettingsViewModel()
    : _repository = GymSettingsRepository(locator<AppDatabase>()),
      _shortcutRepository = DashboardShortcutRepository(locator<AppDatabase>()),
      _backupService = DatabaseBackupService(locator<AppDatabase>());

  final GymSettingsRepository _repository;
  final DashboardShortcutRepository _shortcutRepository;
  final DatabaseBackupService _backupService;
  final AuthRepository _authRepository = AuthRepository(locator<AppDatabase>());

  bool get canManageSettings =>
      locator<AuthSessionService>().can(AppPermission.manageGymSettings);
  final formKey = GlobalKey<FormState>();
  final gymNameController = TextEditingController();
  final phoneController = TextEditingController();
  final emailController = TextEditingController();
  final addressController = TextEditingController();
  final currencyController = TextEditingController(text: 'PKR');
  int sessionTimeoutMinutes = 5;
  static const sessionTimeoutOptions = [1, 2, 5, 10, 15, 30, 60];

  String? feedbackMessage;
  bool saved = false;
  List<String> selectedShortcutIds =
      DashboardShortcutRepository.defaultShortcutIds;
  String? shortcutFeedbackMessage;
  bool shortcutsSaved = false;
  String? backupFeedbackMessage;
  String? backupFileName;
  int? backupFileSizeBytes;
  bool backupSaved = false;
  List<DatabaseBackupResult> backupHistory = [];
  List<SecurityActivityEntry> securityActivity = [];
  List<ActiveSessionEntry> activeSessions = [];
  String? activeSessionsError;
  String? securityActivityError;

  Future<void> initialise() async {
    setBusy(true);
    try {
      try {
        selectedShortcutIds = await _shortcutRepository.getShortcutIds();
      } catch (_) {
        shortcutFeedbackMessage =
            'Dashboard shortcuts could not be loaded. Please try again.';
      }

      if (canManageSettings) {
        await loadSecurityActivity();
        await loadActiveSessions();
        try {
          backupHistory = await _backupService.listBackups();
        } catch (_) {
          backupFeedbackMessage = 'Backup history could not be loaded.';
        }
        try {
          final settings = await _repository.getSettings();
          if (settings != null) {
            gymNameController.text = settings.gymName;
            phoneController.text = settings.phone ?? '';
            emailController.text = settings.email ?? '';
            addressController.text = settings.address ?? '';
            currencyController.text = settings.currencyCode;
            sessionTimeoutMinutes = settings.sessionTimeoutMinutes;
            locator<AuthSessionService>().setSessionTimeoutMinutes(sessionTimeoutMinutes);
          }
        } catch (_) {
          feedbackMessage =
              'Gym settings could not be loaded. Please try again.';
        }
      }
    } finally {
      setBusy(false);
    }
  }

  Future<void> loadSecurityActivity() async {
    final actor = locator<AuthSessionService>().currentUser;
    if (actor == null || actor.role != UserRole.admin) return;
    try {
      securityActivity = await _authRepository.listSecurityActivity(actor: actor);
      securityActivityError = null;
    } catch (_) {
      securityActivityError = 'Security activity could not be loaded.';
    }
    notifyListeners();
  }

  Future<void> loadActiveSessions() async {
    final actor = locator<AuthSessionService>().currentUser;
    if (actor == null || actor.role != UserRole.admin) return;
    try {
      activeSessions = await _authRepository.listActiveSessions(actor: actor);
      activeSessionsError = null;
    } catch (_) {
      activeSessionsError = 'Active sessions could not be loaded.';
    }
    notifyListeners();
  }

  Future<void> forceSignOut(int accountId) async {
    final actor = locator<AuthSessionService>().currentUser;
    if (actor == null || actor.role != UserRole.admin) return;
    setBusy(true);
    try {
      await _authRepository.forceSignOut(
        actor: actor,
        targetAccountId: accountId,
      );
      await loadActiveSessions();
      await loadSecurityActivity();
    } catch (error) {
      activeSessionsError = error.toString().replaceFirst('Bad state: ', '');
    } finally {
      setBusy(false);
    }
  }

  void setSessionTimeout(int minutes) {
    if (!sessionTimeoutOptions.contains(minutes)) return;
    sessionTimeoutMinutes = minutes;
    notifyListeners();
  }

  void toggleShortcut(String id, bool selected) {
    final updated = [...selectedShortcutIds];
    if (selected) {
      if (updated.length >= 4 || updated.contains(id)) return;
      updated.add(id);
    } else {
      updated.remove(id);
    }
    selectedShortcutIds = updated;
    shortcutsSaved = false;
    shortcutFeedbackMessage = null;
    notifyListeners();
  }

  Future<void> saveShortcuts() async {
    setBusy(true);
    shortcutsSaved = false;
    shortcutFeedbackMessage = null;
    try {
      await _shortcutRepository.saveShortcutIds(selectedShortcutIds);
      shortcutsSaved = true;
      shortcutFeedbackMessage = 'Dashboard shortcuts saved on this device.';
    } catch (_) {
      shortcutFeedbackMessage =
          'Dashboard shortcuts could not be saved. Please try again.';
    } finally {
      setBusy(false);
    }
  }

  Future<void> createDatabaseBackup() async {
    if (!canManageSettings) {
      backupSaved = false;
      backupFeedbackMessage =
          'You do not have permission to create a database backup.';
      notifyListeners();
      return;
    }

    setBusy(true);
    backupSaved = false;
    backupFeedbackMessage = null;
    try {
      final result = await _backupService.createBackup();
      backupSaved = true;
      backupHistory = await _backupService.listBackups();
      backupFileName = result.fileName;
      backupFileSizeBytes = result.fileSizeBytes;
      backupFeedbackMessage =
          'Verified backup saved on this device. Keep a separate copy before changing or resetting the device.';
    } catch (_) {
      backupFeedbackMessage =
          'Backup could not be created. Your existing database was not replaced.';
    } finally {
      setBusy(false);
    }
  }



  Future<void> selectAndStageRestore() async {
    if (!canManageSettings) return;
    setBusy(true);
    backupSaved = false;
    backupFeedbackMessage = null;
    try {
      final selection = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['sqlite', 'json'],
        allowMultiple: true,
        withData: false,
      );
      if (selection == null) return;
      final selectedFiles = selection.files
          .where((item) => item.path != null)
          .toList(growable: false);
      final databaseEntry = selectedFiles.cast<PlatformFile?>().firstWhere(
        (item) => item!.name.toLowerCase().endsWith('.sqlite'),
        orElse: () => null,
      );
      if (databaseEntry == null) {
        backupFeedbackMessage = 'Select both the .sqlite backup and its .sqlite.json manifest.';
        return;
      }
      final manifestName = '${databaseEntry.name}.json'.toLowerCase();
      final manifestEntry = selectedFiles.cast<PlatformFile?>().firstWhere(
        (item) => item!.name.toLowerCase() == manifestName,
        orElse: () => null,
      );
      if (manifestEntry == null) {
        backupFeedbackMessage = 'The matching backup manifest is required. Share or copy both backup files.';
        return;
      }
      await _backupService.stageRestore(
        backupFile: File(databaseEntry.path!),
        manifestFile: File(manifestEntry.path!),
      );
      backupSaved = true;
      backupFeedbackMessage =
          'Restore is safely staged. Fully close and reopen the app to apply it. A safety backup of the current database was created first.';
    } catch (error) {
      backupSaved = false;
      backupFeedbackMessage =
          'Restore could not be staged: ${error.toString().replaceFirst('Exception: ', '')}';
    } finally {
      setBusy(false);
    }
  }
  Future<void> shareBackup(DatabaseBackupResult backup) async {
    if (!canManageSettings) return;
    setBusy(true);
    backupFeedbackMessage = null;
    try {
      final valid = await _backupService.verifyBackup(backup);
      if (!valid) {
        backupSaved = false;
        backupFeedbackMessage =
            'This backup failed verification and cannot be shared.';
        return;
      }
      await SharePlus.instance.share(
        ShareParams(
          files: [
            XFile(backup.file.path),
            XFile(backup.manifestFile.path),
          ],
          subject: 'Gym database backup',
          text: 'Gym Management System database backup. Keep this file secure.',
        ),
      );
      backupFeedbackMessage = 'Backup opened in the device share menu.';
      backupSaved = true;
    } catch (_) {
      backupSaved = false;
      backupFeedbackMessage = 'Backup could not be shared. Please try again.';
    } finally {
      setBusy(false);
    }
  }

  Future<void> shareEncryptedBackup(
    DatabaseBackupResult backup, {
    required String password,
  }) async {
    if (!canManageSettings) return;
    setBusy(true);
    backupSaved = false;
    backupFeedbackMessage = null;
    try {
      final encryptedFile = await _backupService.createEncryptedExport(
        backup,
        password: password,
      );
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(encryptedFile.path)],
          subject: 'Encrypted Gym database backup',
          text: 'Password-protected Gym Management System backup. Keep your password separately; it cannot be recovered.',
        ),
      );
      backupSaved = true;
      backupFeedbackMessage = 'Encrypted backup opened in the device share menu.';
    } catch (error) {
      backupFeedbackMessage =
          'Encrypted export failed: ${error.toString().replaceFirst('Exception: ', '')}';
    } finally {
      setBusy(false);
    }
  }

  Future<void> selectAndStageEncryptedRestore({
    required String password,
  }) async {
    if (!canManageSettings) return;
    setBusy(true);
    backupSaved = false;
    backupFeedbackMessage = null;
    try {
      final selection = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['gymbackup'],
        allowMultiple: false,
        withData: false,
      );
      if (selection == null || selection.files.isEmpty) return;
      final selected = selection.files.first;
      final path = selected.path;
      if (path == null) {
        throw StateError('The selected backup file path is unavailable.');
      }
      await _backupService.stageEncryptedRestore(
        encryptedFile: File(path),
        password: password,
      );
      backupSaved = true;
      backupFeedbackMessage =
          'Encrypted restore is safely staged. Fully close and reopen the app to apply it. A safety backup was created first.';
    } catch (error) {
      backupFeedbackMessage =
          'Encrypted restore failed: ${error.toString().replaceFirst('Exception: ', '')}';
    } finally {
      setBusy(false);
    }
  }

  Future<void> save() async {
    if (!canManageSettings) {
      feedbackMessage = 'You do not have permission to manage gym settings.';
      notifyListeners();
      return;
    }
    if (!(formKey.currentState?.validate() ?? false)) return;
    setBusy(true);
    saved = false;
    feedbackMessage = null;
    try {
      await _repository.saveSettings(
        gymName: gymNameController.text,
        phone: phoneController.text,
        email: emailController.text,
        address: addressController.text,
        currencyCode: currencyController.text,
        sessionTimeoutMinutes: sessionTimeoutMinutes,
      );
      locator<AuthSessionService>().setSessionTimeoutMinutes(sessionTimeoutMinutes);
      saved = true;
      feedbackMessage = 'Gym settings saved on this device.';
    } catch (_) {
      feedbackMessage = 'Settings could not be saved. Please try again.';
    } finally {
      setBusy(false);
    }
  }

  @override
  void dispose() {
    gymNameController.dispose();
    phoneController.dispose();
    emailController.dispose();
    addressController.dispose();
    currencyController.dispose();
    super.dispose();
  }
}
