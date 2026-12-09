import 'package:gym_management_flutter/app/app.locator.dart';
import 'package:gym_management_flutter/database/app_database.dart';
import 'package:gym_management_flutter/repositories/dashboard_repository.dart';
import 'package:stacked/stacked.dart';

class DashboardViewModel extends BaseViewModel {
  DashboardViewModel()
      : _repository = DashboardRepository(locator<AppDatabase>());

  final DashboardRepository _repository;

  DashboardSummary? summary;
  String? errorMessage;

  Future<void> initialise() async {
    setBusy(true);
    errorMessage = null;
    try {
      summary = await _repository.loadSummary();
    } catch (error) {
      errorMessage = 'Dashboard data could not be loaded. Please retry.';
    } finally {
      setBusy(false);
    }
  }
}
