import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

class NotificationService {
  static const int _timerNotificationId = 4101;

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  bool _initialized = false;
  bool _permissionRequested = false;

  Future<void> initialize() async {
    if (_initialized) return;
    try {
      tz_data.initializeTimeZones();
      final info = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(info.identifier));
      const android = AndroidInitializationSettings('ic_stat_pomowork');
      await _plugin.initialize(
        settings: const InitializationSettings(android: android),
      );
      _initialized = true;
    } catch (error) {
      debugPrint('Bildirim servisi başlatılamadı: $error');
    }
  }

  Future<void> requestPermissions({
    bool force = false,
    bool requestExact = false,
  }) async {
    if (!_initialized) await initialize();
    if (_permissionRequested && !force) return;
    _permissionRequested = true;
    try {
      final android = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      final granted = await android?.requestNotificationsPermission();
      if (granted == false) {
        _permissionRequested = false;
      }
      if (requestExact) {
        await android?.requestExactAlarmsPermission();
      }
    } catch (error) {
      debugPrint('Bildirim izni istenemedi: $error');
    }
  }

  Future<void> scheduleStep({
    required DateTime deadline,
    required String title,
    required String body,
  }) async {
    if (!_initialized) await initialize();
    if (!_initialized) return;
    if (!deadline.isAfter(DateTime.now())) return;
    final scheduled = tz.TZDateTime.from(deadline, tz.local);
    const details = NotificationDetails(
      android: AndroidNotificationDetails(
        'pomowork_timer',
        'Pomowork zamanlayıcı',
        channelDescription: 'Pomodoro adım bitiş uyarıları',
        importance: Importance.max,
        priority: Priority.high,
        category: AndroidNotificationCategory.alarm,
        playSound: true,
        enableVibration: true,
      ),
    );
    try {
      await _plugin.zonedSchedule(
        id: _timerNotificationId,
        title: title,
        body: body,
        scheduledDate: scheduled,
        notificationDetails: details,
        androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
      );
    } catch (_) {
      try {
        await _plugin.zonedSchedule(
          id: _timerNotificationId,
          title: title,
          body: body,
          scheduledDate: scheduled,
          notificationDetails: details,
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        );
      } catch (error) {
        debugPrint('Zamanlanmış bildirim kurulamadı: $error');
      }
    }
  }

  Future<void> cancel() async {
    if (!_initialized) return;
    try {
      await _plugin.cancel(id: _timerNotificationId);
    } catch (_) {}
  }
}
