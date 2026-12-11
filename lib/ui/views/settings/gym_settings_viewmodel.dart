import 'package:flutter/material.dart';
import 'package:gym_management_flutter/app/app.locator.dart';
import 'package:gym_management_flutter/database/app_database.dart';
import 'package:gym_management_flutter/auth/auth_session_service.dart';
import 'package:gym_management_flutter/auth/role_permissions.dart';
import 'package:gym_management_flutter/repositories/dashboard_shortcut_repository.dart';
import 'package:gym_management_flutter/repositories/gym_settings_repository.dart';
import 'package:gym_management_flutter/services/database_backup_service.dart';
import 'package:stacked/stacked.dart';

class GymSettingsViewModel extends BaseViewModel {
  GymSettingsViewModel()
    : _repository = GymSettingsRepository(locator<AppDatabase>()),
      _shortcutRepository = DashboardShortcutRepository(locator<AppDatabase>()),
      _backupService = DatabaseBackupService(locator<AppDatabase>());

  final GymSettingsRepository _repository;
  final DashboardShortcutRepository _shortcutRepository;
  final DatabaseBackupService _backupService;

  bool get canManageSettings =>
      locator<AuthSessionService>().can(AppPermission.manageGymSettings);
  final formKey = GlobalKey<FormState>();
  final gymNameController = TextEditingController();
  final phoneController = TextEditingController();
  final emailController = TextEditingController();
  final addressController = TextEditingController();
  final currencyController = TextEditingController(text: 'PKR');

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
        try {
          final settings = await _repository.getSettings();
          if (settings != null) {
            gymNameController.text = settings.gymName;
            phoneController.text = settings.phone ?? '';
            emailController.text = settings.email ?? '';
            addressController.text = settings.address ?? '';
            currencyController.text = settings.currencyCode;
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
