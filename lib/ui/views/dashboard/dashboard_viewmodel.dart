import 'package:gym_management_flutter/app/app.locator.dart';
import 'package:gym_management_flutter/database/app_database.dart';
import 'package:gym_management_flutter/repositories/dashboard_repository.dart';
import 'package:gym_management_flutter/repositories/dashboard_shortcut_repository.dart';
import 'package:stacked/stacked.dart';

class DashboardViewModel extends BaseViewModel {
  DashboardViewModel()
    : _repository = DashboardRepository(locator<AppDatabase>()),
      _shortcutRepository = DashboardShortcutRepository(locator<AppDatabase>());

  final DashboardRepository _repository;
  final DashboardShortcutRepository _shortcutRepository;

  DashboardSummary? summary;
  String? errorMessage;
  String? shortcutErrorMessage;
  List<String> shortcutIds = DashboardShortcutRepository.defaultShortcutIds;

  Future<List<Member>> getMembers({bool activeOnly = false}) =>
      _repository.getMembers(activeOnly: activeOnly);

  Future<List<DashboardActiveSubscription>> getActiveSubscriptions() =>
      _repository.getActiveSubscriptions();

  Future<List<DashboardAttendanceEntry>> getTodayAttendance() =>
      _repository.getTodayAttendance();

  Future<List<DashboardCollectionEntry>> getTodayCollections() =>
      _repository.getTodayCollections();

  Future<void> initialise() async {
    setBusy(true);
    errorMessage = null;
    try {
      summary = await _repository.loadSummary();
    } catch (_) {
      errorMessage = 'Dashboard data could not be loaded. Please retry.';
    }
    try {
      shortcutIds = await _shortcutRepository.getShortcutIds();
      shortcutErrorMessage = null;
    } catch (_) {
      shortcutErrorMessage =
          'Dashboard shortcuts could not be loaded. Please retry.';
    } finally {
      setBusy(false);
    }
  }
}
