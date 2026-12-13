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
import 'package:gym_management_flutter/services/app_theme_service.dart';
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
  ThemeMode get themeMode => locator<AppThemeService>().themeMode;
  final formKey = GlobalKey<FormState>();
  final gymNameController = TextEditingController();
  final phoneController = TextEditingController();
  final emailController = TextEditingController();
  final addressController = TextEditingController();
  final currencyController = TextEditingController(text: 'PKR');
  int sessionTimeoutMinutes = 5;
  int securityLogRetentionDays = 365;
  static const securityLogRetentionOptions = [30, 90, 180, 365, 730];

  String? feedbackMessage;
  String? themePreferenceError;
  bool isSavingThemeMode = false;
  bool saved = false;
  List<String> selectedShortcutIds =
      DashboardShortcutRepository.defaultShortcutIds;
  String? shortcutFeedbackMessage;
  bool shortcutsSaved = false;
  bool showTabIcons = true;
  String? tabIconsFeedbackMessage;
  String? backupFeedbackMessage;
  String? backupFileName;
  int? backupFileSizeBytes;
  bool backupSaved = false;
  List<DatabaseBackupResult> backupHistory = [];
  List<SecurityActivityEntry> securityActivity = [];
  List<AccountSecurityStatus> accountSecurityStatuses = [];
  String securityEventFilter = 'all';
  List<ActiveSessionEntry> activeSessions = [];
  String? activeSessionsError;
  String? securityActivityError;

  Future<void> initialise() async {
    setBusy(true);
    try {
      try {
        selectedShortcutIds = await _shortcutRepository.getShortcutIds();
        showTabIcons = await _shortcutRepository.getTabIconsVisible();
      } catch (_) {
        shortcutFeedbackMessage =
            'Dashboard shortcuts could not be loaded. Please try again.';
      }

      if (canManageSettings) {
        await loadSecurityActivity();
        await loadAccountSecurityStatuses();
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
            securityLogRetentionDays = settings.securityLogRetentionDays;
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

  Future<void> setThemeMode(ThemeMode mode) async {
    if (isSavingThemeMode || mode == themeMode) return;
    isSavingThemeMode = true;
    themePreferenceError = null;
    notifyListeners();
    try {
      await locator<AppThemeService>().setThemeMode(mode);
    } catch (_) {
      themePreferenceError = 'Theme preference could not be saved.';
    } finally {
      isSavingThemeMode = false;
      notifyListeners();
    }
  }

  Future<void> loadSecurityActivity() async {
    final actor = locator<AuthSessionService>().currentUser;
    if (actor == null || actor.role != UserRole.admin) return;
    try {
      securityActivity = await _authRepository.listSecurityActivity(
        actor: actor,
      );
      securityActivityError = null;
    } catch (_) {
      securityActivityError = 'Security activity could not be loaded.';
    }
    notifyListeners();
  }

  List<SecurityActivityEntry> get filteredSecurityActivity {
    final now = DateTime.now();
    // Filtering remains local; summary counts are exposed separately.
    switch (securityEventFilter) {
      case 'failed':
        return securityActivity
            .where(
              (event) =>
                  event.eventType == 'login_failed' ||
                  event.eventType == 'login_blocked' ||
                  event.eventType == 'reauthentication_failed' ||
                  event.eventType == 'password_change_failed',
            )
            .toList(growable: false);
      case 'lockouts':
        return securityActivity
            .where(
              (event) =>
                  event.eventType == 'account_locked' ||
                  event.eventType == 'account_unlocked',
            )
            .toList(growable: false);
      case 'account':
        return securityActivity
            .where(
              (event) =>
                  event.eventType.startsWith('account_') ||
                  event.eventType == 'admin_password_reset' ||
                  event.eventType == 'session_revoked',
            )
            .toList(growable: false);
      case 'today':
        return securityActivity
            .where(
              (event) =>
                  event.occurredAt.year == now.year &&
                  event.occurredAt.month == now.month &&
                  event.occurredAt.day == now.day,
            )
            .toList(growable: false);
      default:
        return securityActivity;
    }
  }

  int get failedSecurityEvents => securityActivity
      .where(
        (event) =>
            event.eventType == 'login_failed' ||
            event.eventType == 'login_blocked' ||
            event.eventType == 'reauthentication_failed' ||
            event.eventType == 'password_change_failed',
      )
      .length;

  int get lockedAccountCount => accountSecurityStatuses
      .where(
        (entry) =>
            entry.lockedUntil != null &&
            entry.lockedUntil!.isAfter(DateTime.now()),
      )
      .length;

  int get securityEventsToday => securityActivity.where((event) {
    final now = DateTime.now();
    return event.occurredAt.year == now.year &&
        event.occurredAt.month == now.month &&
        event.occurredAt.day == now.day;
  }).length;

  void setSecurityEventFilter(String filter) {
    securityEventFilter = filter;
    notifyListeners();
  }

  Future<void> loadAccountSecurityStatuses() async {
    final actor = locator<AuthSessionService>().currentUser;
    if (actor == null || actor.role != UserRole.admin) return;
    try {
      accountSecurityStatuses = await _authRepository.listAccountSecurityStatus(
        actor: actor,
      );
      securityActivityError = null;
    } catch (_) {
      securityActivityError = 'Account security status could not be loaded.';
    }
    notifyListeners();
  }

  void setSecurityLogRetentionDays(int days) {
    if (!securityLogRetentionOptions.contains(days)) return;
    securityLogRetentionDays = days;
    saved = false;
    notifyListeners();
  }

  Future<void> exportSecurityLogs() async {
    final actor = locator<AuthSessionService>().currentUser;
    if (actor == null || actor.role != UserRole.admin) return;
    setBusy(true);
    try {
      final csv = await _authRepository.exportSecurityActivityCsv(actor: actor);
      final stamp = DateTime.now().toUtc().toIso8601String().replaceAll(
        ':',
        '-',
      );
      final file = File(
        '${Directory.systemTemp.path}/gym_security_audit_$stamp.csv',
      );
      await file.writeAsString(csv, flush: true);
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path, mimeType: 'text/csv')],
          subject: 'Gym security audit log',
          text: 'Security audit export. Keep this file private.',
        ),
      );
      securityActivityError = null;
    } catch (error) {
      securityActivityError =
          'Security log export failed: ${error.toString().replaceFirst('Exception: ', '')}';
    } finally {
      setBusy(false);
    }
  }

  Future<int?> purgeSecurityLogs() async {
    final actor = locator<AuthSessionService>().currentUser;
    if (actor == null || actor.role != UserRole.admin) return null;
    setBusy(true);
    try {
      final deleted = await _authRepository.purgeSecurityActivity(
        actor: actor,
        retentionDays: securityLogRetentionDays,
      );
      await loadSecurityActivity();
      return deleted;
    } catch (error) {
      securityActivityError =
          'Security log cleanup failed: ${error.toString()}';
      return null;
    } finally {
      setBusy(false);
    }
  }

  Future<void> unlockAccount(int accountId) async {
    final actor = locator<AuthSessionService>().currentUser;
    if (actor == null || actor.role != UserRole.admin) return;
    setBusy(true);
    try {
      await _authRepository.unlockAccount(
        actor: actor,
        targetAccountId: accountId,
      );
      await loadAccountSecurityStatuses();
      await loadSecurityActivity();
    } catch (error) {
      securityActivityError = error.toString().replaceFirst('Bad state: ', '');
    } finally {
      setBusy(false);
    }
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

  Future<void> setTabIconsVisible(bool visible) async {
    final previous = showTabIcons;
    showTabIcons = visible;
    tabIconsFeedbackMessage = null;
    notifyListeners();
    try {
      await _shortcutRepository.saveTabIconsVisible(visible);
      tabIconsFeedbackMessage = 'Tab icon preference saved on this device.';
    } catch (_) {
      showTabIcons = previous;
      tabIconsFeedbackMessage =
          'Tab icon preference could not be saved. Please try again.';
    }
    notifyListeners();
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
        backupFeedbackMessage =
            'Select both the .sqlite backup and its .sqlite.json manifest.';
        return;
      }
      final manifestName = '${databaseEntry.name}.json'.toLowerCase();
      final manifestEntry = selectedFiles.cast<PlatformFile?>().firstWhere(
        (item) => item!.name.toLowerCase() == manifestName,
        orElse: () => null,
      );
      if (manifestEntry == null) {
        backupFeedbackMessage =
            'The matching backup manifest is required. Share or copy both backup files.';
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
          files: [XFile(backup.file.path), XFile(backup.manifestFile.path)],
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
          text:
              'Password-protected Gym Management System backup. Keep your password separately; it cannot be recovered.',
        ),
      );
      backupSaved = true;
      backupFeedbackMessage =
          'Encrypted backup opened in the device share menu.';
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
        securityLogRetentionDays: securityLogRetentionDays,
      );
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
