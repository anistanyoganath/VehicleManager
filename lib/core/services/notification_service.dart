import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

class NotificationService {
  static final FlutterLocalNotificationsPlugin _notificationsPlugin =
      FlutterLocalNotificationsPlugin();
  static bool _canScheduleExactAlarms = false;

  static Future<void> init() async {
    if (!_isMobilePlatform) return;

    tzdata.initializeTimeZones();

    const AndroidInitializationSettings androidSettings =
        AndroidInitializationSettings('@mipmap/ic_launcher');

    const DarwinInitializationSettings iosSettings =
        DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        );

    const InitializationSettings settings = InitializationSettings(
      android: androidSettings,
      iOS: iosSettings,
    );

    await _notificationsPlugin.initialize(settings);
  }

  static Future<bool> requestPermissions() async {
    if (!_isMobilePlatform) return true;

    bool notificationsAllowed = true;
    final androidPlugin = _notificationsPlugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    if (androidPlugin != null) {
      notificationsAllowed =
          await androidPlugin.requestNotificationsPermission() ?? false;
      if (notificationsAllowed) {
        _canScheduleExactAlarms =
            await androidPlugin.requestExactAlarmsPermission() ?? false;
      }
    }

    final darwinPlugin = _notificationsPlugin
        .resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin
        >();
    if (darwinPlugin != null) {
      notificationsAllowed =
          await darwinPlugin.requestPermissions(
            alert: true,
            badge: true,
            sound: true,
          ) ??
          false;
    }
    return notificationsAllowed;
  }

  static Future<void> showNotification({
    required int id,
    required String title,
    required String body,
    bool soundEnabled = true,
  }) async {
    if (!_isMobilePlatform) return;
    final details = NotificationDetails(
      android: AndroidNotificationDetails(
        'vehicle_reminders',
        'Vehicle Reminders',
        importance: Importance.high,
        priority: Priority.high,
        playSound: soundEnabled,
      ),
      iOS: DarwinNotificationDetails(presentSound: soundEnabled),
    );

    await _notificationsPlugin.show(id, title, body, details);
  }

  static Future<void> scheduleNotification({
    required int id,
    required String title,
    required String body,
    required DateTime scheduledDate,
    bool soundEnabled = true,
  }) async {
    if (!_isMobilePlatform) return;
    final details = NotificationDetails(
      android: AndroidNotificationDetails(
        'vehicle_reminders',
        'Vehicle Reminders',
        importance: Importance.high,
        priority: Priority.high,
        playSound: soundEnabled,
      ),
      iOS: DarwinNotificationDetails(presentSound: soundEnabled),
    );

    await _notificationsPlugin.zonedSchedule(
      id,
      title,
      body,
      tz.TZDateTime.from(scheduledDate, tz.local),
      details,
      androidScheduleMode: _canScheduleExactAlarms
          ? AndroidScheduleMode.exactAllowWhileIdle
          : AndroidScheduleMode.inexactAllowWhileIdle,
      uiLocalNotificationDateInterpretation:
          UILocalNotificationDateInterpretation.absoluteTime,
    );
  }

  static Future<void> cancel(int id) async {
    if (!_isMobilePlatform) return;
    await _notificationsPlugin.cancel(id);
  }

  static bool get _isMobilePlatform =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);
}
