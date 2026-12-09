import 'package:flutter/material.dart';
import 'package:gym_management_flutter/app/app.locator.dart';
import 'package:gym_management_flutter/database/app_database.dart';
import 'package:gym_management_flutter/repositories/gym_settings_repository.dart';
import 'package:stacked/stacked.dart';

class GymSettingsViewModel extends BaseViewModel {
  GymSettingsViewModel()
      : _repository = GymSettingsRepository(locator<AppDatabase>());

  final GymSettingsRepository _repository;
  final formKey = GlobalKey<FormState>();
  final gymNameController = TextEditingController();
  final phoneController = TextEditingController();
  final emailController = TextEditingController();
  final addressController = TextEditingController();
  final currencyController = TextEditingController(text: 'PKR');

  String? feedbackMessage;
  bool saved = false;

  Future<void> initialise() async {
    setBusy(true);
    try {
      final settings = await _repository.getSettings();
      if (settings != null) {
        gymNameController.text = settings.gymName;
        phoneController.text = settings.phone ?? '';
        emailController.text = settings.email ?? '';
        addressController.text = settings.address ?? '';
        currencyController.text = settings.currencyCode;
      }
    } finally {
      setBusy(false);
    }
  }

  Future<void> save() async {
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
