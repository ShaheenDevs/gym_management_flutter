import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:gym_management_flutter/database/app_database.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

/// Bridges persisted reminder records to Android's local notification tray.
class LocalNotificationService {
  LocalNotificationService();

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  bool _initialized = false;

  Future<void> initialize() async {
    if (_initialized) return;

    tz_data.initializeTimeZones();
    final deviceTimezone = await FlutterTimezone.getLocalTimezone();
    tz.setLocalLocation(tz.getLocation(deviceTimezone.identifier));

    const settings = InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
    );
    await _plugin.initialize(settings: settings);
    _initialized = true;
  }

  Future<bool> requestPermission() async {
    _ensureInitialized();
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    return await android?.requestNotificationsPermission() ?? false;
  }

  /// Keeps future unread reminders aligned with the SQLite reminder centre.
  /// Inexact alarms avoid requiring the special Alarms & reminders permission.
  Future<void> syncReminders(List<LocalNotification> reminders) async {
    _ensureInitialized();
    final now = DateTime.now();
    final eligible = reminders.where((item) {
      final due = item.scheduledAt;
      final dueToday =
          due.year == now.year && due.month == now.month && due.day == now.day;
      return item.dismissedAt == null &&
          item.readAt == null &&
          (due.isAfter(now) || dueToday);
    }).toList()..sort((a, b) => a.scheduledAt.compareTo(b.scheduledAt));

    // Android limits the number of simultaneously scheduled alarms. Keep the
    // nearest reminders scheduled; later ones are picked up on the next sync.
    final scheduled = eligible.take(450).toList();
    final desiredIds = scheduled.map((item) => item.id).toSet();
    final pending = await _plugin.pendingNotificationRequests();

    for (final request in pending) {
      if (!desiredIds.contains(request.id)) {
        await _plugin.cancel(id: request.id);
      }
    }

    const details = NotificationDetails(
      android: AndroidNotificationDetails(
        'gym_management_reminders',
        'Gym reminders',
        channelDescription:
            'Membership, payment, birthday, inventory and equipment reminders.',
        importance: Importance.high,
        priority: Priority.high,
        icon: '@mipmap/ic_launcher',
      ),
    );

    for (final item in scheduled) {
      await _plugin.zonedSchedule(
        id: item.id,
        title: item.title,
        body: item.message,
        scheduledDate: tz.TZDateTime.from(
          item.scheduledAt.isAfter(now)
              ? item.scheduledAt
              : now.add(const Duration(seconds: 10)),
          tz.local,
        ),
        notificationDetails: details,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        payload: 'reminder:${item.id}',
      );
    }
  }

  void _ensureInitialized() {
    if (!_initialized) {
      throw StateError('Local notifications have not been initialized.');
    }
  }
}
