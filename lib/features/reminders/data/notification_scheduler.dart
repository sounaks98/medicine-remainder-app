import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

/// Notification permission and exact-alarm readiness (dose audio uses `alarm`).
class NotificationScheduler {
  NotificationScheduler({FlutterLocalNotificationsPlugin? plugin})
      : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  final FlutterLocalNotificationsPlugin _plugin;

  static Future<NotificationScheduler> create() async {
    final scheduler = NotificationScheduler();
    await scheduler._initialize();
    return scheduler;
  }

  Future<void> _initialize() async {
    const androidSettings = AndroidInitializationSettings('@mipmap/ic_launcher');
    const settings = InitializationSettings(android: androidSettings);
    await _plugin.initialize(settings);
  }

  AndroidFlutterLocalNotificationsPlugin? get _android =>
      _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();

  Future<bool> requestPermissionIfNeeded() async {
    if (defaultTargetPlatform != TargetPlatform.android) {
      return true;
    }
    final granted = await _android?.requestNotificationsPermission();
    return granted ?? true;
  }

  Future<bool> canScheduleExactAlarms() async {
    if (defaultTargetPlatform != TargetPlatform.android) {
      return true;
    }
    return await _android?.canScheduleExactNotifications() ?? true;
  }

  /// Notifications + exact-alarm permission before scheduling medicine reminders.
  Future<void> ensureAndroidAlarmSchedulingReady() async {
    if (defaultTargetPlatform != TargetPlatform.android) {
      return;
    }
    await requestPermissionIfNeeded();
    final canExact = await canScheduleExactAlarms();
    if (!canExact) {
      await _android?.requestExactAlarmsPermission();
    }
  }

  Future<bool> openExactAlarmSettings() async {
    if (defaultTargetPlatform != TargetPlatform.android) {
      return false;
    }
    return await _android?.requestExactAlarmsPermission() ?? false;
  }
}