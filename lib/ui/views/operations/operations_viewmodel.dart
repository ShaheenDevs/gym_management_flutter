import 'package:drift/drift.dart';
import 'package:gym_management_flutter/app/app.locator.dart';
import 'package:gym_management_flutter/auth/auth_session_service.dart';
import 'package:gym_management_flutter/auth/role_permissions.dart';
import 'package:gym_management_flutter/database/app_database.dart';
import 'package:gym_management_flutter/repositories/operations_repository.dart';
import 'package:gym_management_flutter/services/local_notification_service.dart';
import 'package:stacked/stacked.dart';

class OperationsViewModel extends BaseViewModel {
  OperationsViewModel()
    : _repository = OperationsRepository(locator<AppDatabase>()),
      _session = locator<AuthSessionService>(),
      _notificationService = locator<LocalNotificationService>();

  final OperationsRepository _repository;
  final AuthSessionService _session;
  final LocalNotificationService _notificationService;

  List<GymEquipmentData> equipment = [];
  List<EquipmentMaintenanceData> maintenance = [];
  List<LocalNotification> notifications = [];
  String? errorMessage;
  String? successMessage;

  bool get canManageEquipment => _session.can(AppPermission.manageEquipment);
  bool get canManageNotifications =>
      _session.can(AppPermission.manageNotifications);
  int get unreadCount =>
      notifications.where((item) => item.readAt == null).length;

  Future<void> initialise() async {
    if (!canManageEquipment && !canManageNotifications) {
      errorMessage = 'You do not have permission to access operations.';
      notifyListeners();
      return;
    }
    setBusy(true);
    errorMessage = null;
    try {
      if (canManageNotifications) {
        await _repository.generateSystemNotifications();
      }
      final results = await Future.wait([
        canManageEquipment
            ? _repository.getEquipment()
            : Future.value(<GymEquipmentData>[]),
        canManageEquipment
            ? _repository.getMaintenance()
            : Future.value(<EquipmentMaintenanceData>[]),
        canManageNotifications
            ? _repository.getNotifications()
            : Future.value(<LocalNotification>[]),
      ]);
      equipment = results[0] as List<GymEquipmentData>;
      maintenance = results[1] as List<EquipmentMaintenanceData>;
      notifications = results[2] as List<LocalNotification>;
      if (canManageNotifications) {
        try {
          await _notificationService.syncReminders(notifications);
        } catch (_) {
          errorMessage =
              'Phone alerts could not be synchronized. Check notification settings.';
        }
      }
    } catch (_) {
      errorMessage = 'Equipment and reminder data could not be loaded.';
    } finally {
      setBusy(false);
    }
  }

  Future<void> addEquipment({
    required String name,
    required String category,
    String? brand,
    String? model,
    String? serialNumber,
    DateTime? purchaseDate,
    required int purchaseCostMinorUnits,
    DateTime? warrantyEndDate,
    required String condition,
    required String status,
    String? location,
    String? notes,
  }) async {
    _requireEquipmentPermission();
    await _repository.addEquipment(
      GymEquipmentCompanion.insert(
        name: name.trim(),
        category: Value(category.trim().isEmpty ? 'General' : category.trim()),
        brand: Value(_clean(brand)),
        model: Value(_clean(model)),
        serialNumber: Value(_clean(serialNumber)),
        purchaseDate: Value(purchaseDate),
        purchaseCostMinorUnits: Value(purchaseCostMinorUnits),
        warrantyEndDate: Value(warrantyEndDate),
        condition: Value(condition),
        status: Value(status),
        location: Value(_clean(location)),
        notes: Value(_clean(notes)),
      ),
    );
    successMessage = 'Equipment saved.';
    await initialise();
  }

  Future<void> updateEquipment({
    required GymEquipmentData item,
    required String name,
    required String category,
    String? brand,
    String? model,
    String? serialNumber,
    DateTime? purchaseDate,
    required int purchaseCostMinorUnits,
    DateTime? warrantyEndDate,
    required String condition,
    required String status,
    String? location,
    String? notes,
  }) async {
    _requireEquipmentPermission();
    await _repository.updateEquipment(
      item.copyWith(
        name: name.trim(),
        category: category.trim().isEmpty ? 'General' : category.trim(),
        brand: Value(_clean(brand)),
        model: Value(_clean(model)),
        serialNumber: Value(_clean(serialNumber)),
        purchaseDate: Value(purchaseDate),
        purchaseCostMinorUnits: purchaseCostMinorUnits,
        warrantyEndDate: Value(warrantyEndDate),
        condition: condition,
        status: status,
        location: Value(_clean(location)),
        notes: Value(_clean(notes)),
        updatedAt: DateTime.now(),
      ),
    );
    successMessage = 'Equipment updated.';
    await initialise();
  }

  Future<void> setEquipmentStatus(int id, String status) async {
    _requireEquipmentPermission();
    await _repository.setEquipmentStatus(id, status);
    successMessage = 'Equipment status updated.';
    await initialise();
  }

  Future<void> addMaintenance({
    required int equipmentId,
    required String maintenanceType,
    required String description,
    required int costMinorUnits,
    String? performedBy,
    required DateTime performedAt,
    DateTime? nextDueAt,
    required String status,
  }) async {
    _requireEquipmentPermission();
    await _repository.addMaintenance(
      EquipmentMaintenanceCompanion.insert(
        equipmentId: equipmentId,
        maintenanceType: maintenanceType.trim(),
        description: description.trim(),
        costMinorUnits: Value(costMinorUnits),
        performedBy: Value(_clean(performedBy)),
        performedAt: performedAt,
        nextDueAt: Value(nextDueAt),
        status: Value(status),
      ),
    );
    successMessage = 'Maintenance record saved.';
    await initialise();
  }

  Future<void> setMaintenanceStatus(int id, String status) async {
    _requireEquipmentPermission();
    await _repository.setMaintenanceStatus(id, status);
    successMessage = 'Maintenance status updated.';
    await initialise();
  }

  Future<void> requestPhoneNotificationPermission() async {
    _requireNotificationPermission();
    try {
      final granted = await _notificationService.requestPermission();
      successMessage = granted
          ? 'Phone notifications enabled.'
          : 'Notification permission was not granted. In-app reminders remain available.';
      await initialise();
    } catch (_) {
      errorMessage = 'Could not request notification permission.';
      notifyListeners();
    }
  }

  Future<void> createReminder({
    required String title,
    required String message,
    required DateTime scheduledAt,
  }) async {
    _requireNotificationPermission();
    await _repository.createCustomReminder(
      title: title,
      message: message,
      scheduledAt: scheduledAt,
    );
    successMessage = 'Reminder saved on this device.';
    await initialise();
  }

  Future<void> markRead(int id) async {
    _requireNotificationPermission();
    await _repository.markNotificationRead(id);
    await initialise();
  }

  Future<void> dismiss(int id) async {
    _requireNotificationPermission();
    await _repository.dismissNotification(id);
    await initialise();
  }

  String? equipmentName(int id) {
    for (final item in equipment) {
      if (item.id == id) return item.name;
    }
    return null;
  }

  void _requireEquipmentPermission() {
    if (!canManageEquipment) {
      throw StateError('Equipment management permission is required.');
    }
  }

  void _requireNotificationPermission() {
    if (!canManageNotifications) {
      throw StateError('Notification management permission is required.');
    }
  }

  String? _clean(String? value) {
    final clean = value?.trim();
    return clean == null || clean.isEmpty ? null : clean;
  }
}
