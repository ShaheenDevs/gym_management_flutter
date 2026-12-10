import '../database/app_database.dart';
import '../database/daos/operations_dao.dart';

class OperationsRepository {
  OperationsRepository(AppDatabase database) : _dao = database.operationsDao;

  final OperationsDao _dao;

  Future<List<GymEquipmentData>> getEquipment() => _dao.getEquipment();

  Future<int> addEquipment(GymEquipmentCompanion item) =>
      _dao.insertEquipment(item);

  Future<bool> updateEquipment(GymEquipmentData item) =>
      _dao.updateEquipment(item);

  Future<int> setEquipmentStatus(int id, String status) =>
      _dao.setEquipmentStatus(id, status);

  Future<List<EquipmentMaintenanceData>> getMaintenance({
    int? equipmentId,
  }) =>
      _dao.getMaintenance(equipmentId: equipmentId);

  Future<int> addMaintenance(EquipmentMaintenanceCompanion maintenance) =>
      _dao.insertMaintenance(maintenance);

  Future<int> setMaintenanceStatus(int id, String status) =>
      _dao.setMaintenanceStatus(id, status);

  Future<List<LocalNotification>> getNotifications({
    bool includeDismissed = false,
    bool unreadOnly = false,
  }) =>
      _dao.getNotifications(
        includeDismissed: includeDismissed,
        unreadOnly: unreadOnly,
      );

  Future<int> generateSystemNotifications({
    DateTime? now,
    int lookaheadDays = 7,
  }) =>
      _dao.generateSystemNotifications(
        now: now,
        lookaheadDays: lookaheadDays,
      );

  Future<int> createCustomReminder({
    required String title,
    required String message,
    required DateTime scheduledAt,
  }) =>
      _dao.createCustomReminder(
        title: title,
        message: message,
        scheduledAt: scheduledAt,
      );

  Future<int> markNotificationRead(int id) =>
      _dao.markNotificationRead(id);

  Future<int> dismissNotification(int id) =>
      _dao.dismissNotification(id);
}
