import 'package:flutter/foundation.dart';
import 'package:hive/hive.dart';
import 'package:vehiclemanager/core/services/notification_service.dart';
import 'package:vehiclemanager/data/local_db/hive_service.dart';
import 'package:vehiclemanager/data/models/service_record_model.dart';
import 'package:vehiclemanager/data/models/vehicle_model.dart';

class ReminderScheduler {
  static const int _serviceMileageNotificationOffset = 1;
  static const int _serviceDateNotificationOffset = 2;
  static const int _insuranceNotificationOffset = 3;

  static Future<void> syncAll() async {
    if (!_isPlatformSupported) return;

    final vehicles = Hive.box<VehicleModel>(
      HiveService.vehicleBox,
    ).values.toList();
    for (final vehicle in vehicles) {
      await syncVehicle(vehicle);
    }
  }

  static Future<void> syncVehicleById(int vehicleId) async {
    final vehicle = Hive.box<VehicleModel>(
      HiveService.vehicleBox,
    ).get(vehicleId);
    if (vehicle == null) {
      await cancelVehicle(vehicleId);
      return;
    }
    await syncVehicle(vehicle);
  }

  static Future<void> syncVehicle(VehicleModel vehicle) async {
    if (!_isPlatformSupported) return;

    final settings = Hive.box(HiveService.settingsBox);
    final mileageId = _notificationId(
      vehicle.id,
      _serviceMileageNotificationOffset,
    );
    final serviceDateId = _notificationId(
      vehicle.id,
      _serviceDateNotificationOffset,
    );
    final insuranceId = _notificationId(
      vehicle.id,
      _insuranceNotificationOffset,
    );

    if (settings.get('pushEnabled', defaultValue: true) != true) {
      await _cancelNotifications([mileageId, serviceDateId, insuranceId]);
      return;
    }

    final services = Hive.box<ServiceRecordModel>(
      HiveService.serviceBox,
    ).values.where((record) => record.vehicleId == vehicle.id).toList();
    services.sort((a, b) => a.serviceDate.compareTo(b.serviceDate));
    final latestService = services.isEmpty ? null : services.last;
    final soundEnabled =
        settings.get('soundEnabled', defaultValue: true) == true;

    await _syncMileageReminder(
      settings: settings,
      vehicle: vehicle,
      latestService: latestService,
      enabled: settings.get('serviceByKmEnabled', defaultValue: true) == true,
      warningDistance: _asInt(
        settings.get('serviceByKmDistance', defaultValue: 500),
        fallback: 500,
      ).clamp(100, 5000),
      notificationId: mileageId,
      soundEnabled: soundEnabled,
    );

    await _syncServiceDateReminder(
      settings: settings,
      vehicle: vehicle,
      latestService: latestService,
      enabled:
          settings.get('serviceByDateEnabled', defaultValue: false) == true,
      interval:
          settings.get('serviceByDateInterval', defaultValue: '1 Month') ??
          '1 Month',
      notificationId: serviceDateId,
      soundEnabled: soundEnabled,
    );

    await _syncInsuranceReminder(
      settings: settings,
      vehicle: vehicle,
      enabled: settings.get('insuranceEnabled', defaultValue: true) == true,
      daysBefore: _asInt(
        settings.get('insuranceDaysBefore', defaultValue: 30),
        fallback: 30,
      ).clamp(1, 365),
      time: settings.get('insuranceTime', defaultValue: '09:00') ?? '09:00',
      notificationId: insuranceId,
      soundEnabled: soundEnabled,
    );
  }

  static Future<void> cancelVehicle(int vehicleId) async {
    final settings = Hive.box(HiveService.settingsBox);
    await _cancelNotifications([
      _notificationId(vehicleId, _serviceMileageNotificationOffset),
      _notificationId(vehicleId, _serviceDateNotificationOffset),
      _notificationId(vehicleId, _insuranceNotificationOffset),
    ]);
    await settings.delete(_mileageStateKey(vehicleId));
    await settings.delete(_serviceDateStateKey(vehicleId));
    await settings.delete(_insuranceStateKey(vehicleId));
    await settings.delete(_initialMileageKey(vehicleId));
  }

  static Future<void> _syncMileageReminder({
    required Box settings,
    required VehicleModel vehicle,
    required ServiceRecordModel? latestService,
    required bool enabled,
    required int warningDistance,
    required int notificationId,
    required bool soundEnabled,
  }) async {
    final stateKey = _mileageStateKey(vehicle.id);
    final initialMileageKey = _initialMileageKey(vehicle.id);
    if (!enabled) {
      await NotificationService.cancel(notificationId);
      await settings.delete(stateKey);
      return;
    }

    final savedMileage = settings.get(initialMileageKey);
    final nextServiceMileage = ReminderSchedulePolicy.nextServiceMileage(
      latestServiceMileage: latestService?.mileageAtService,
      currentMileage: vehicle.currentMileage,
      savedInitialMileage: savedMileage is int ? savedMileage : null,
    );
    if (latestService != null) {
      await settings.delete(initialMileageKey);
    } else if (savedMileage is! int) {
      await settings.put(initialMileageKey, nextServiceMileage);
    }

    final marker = '$nextServiceMileage:$warningDistance';
    final reminderAtMileage = nextServiceMileage - warningDistance;
    if (vehicle.currentMileage < reminderAtMileage) {
      await NotificationService.cancel(notificationId);
      await settings.delete(stateKey);
      return;
    }
    if (settings.get(stateKey) == marker) return;

    await NotificationService.showNotification(
      id: notificationId,
      title: 'Service due soon',
      body:
          '${vehicle.name}: service is due at $nextServiceMileage km '
          '(${vehicle.currentMileage} km recorded).',
      soundEnabled: soundEnabled,
    );
    await settings.put(stateKey, marker);
  }

  static Future<void> _syncServiceDateReminder({
    required Box settings,
    required VehicleModel vehicle,
    required ServiceRecordModel? latestService,
    required bool enabled,
    required Object interval,
    required int notificationId,
    required bool soundEnabled,
  }) async {
    final stateKey = _serviceDateStateKey(vehicle.id);
    if (!enabled || latestService == null) {
      await NotificationService.cancel(notificationId);
      await settings.delete(stateKey);
      return;
    }

    final intervalMonths = ReminderSchedulePolicy.intervalMonths(interval);
    final reminderDate = ReminderSchedulePolicy.serviceReminderAt(
      latestService.serviceDate,
      intervalMonths,
    );
    final marker =
        '${latestService.id}:$intervalMonths:'
        '${reminderDate.year}-${reminderDate.month}-${reminderDate.day}';

    await _scheduleOrNotify(
      settings: settings,
      stateKey: stateKey,
      marker: marker,
      notificationId: notificationId,
      scheduledDate: reminderDate,
      title: 'Service date reminder',
      body: '${vehicle.name}: service interval is due.',
      soundEnabled: soundEnabled,
    );
  }

  static Future<void> _syncInsuranceReminder({
    required Box settings,
    required VehicleModel vehicle,
    required bool enabled,
    required int daysBefore,
    required Object time,
    required int notificationId,
    required bool soundEnabled,
  }) async {
    final expiryDate = vehicle.insuranceExpiryDate;
    final stateKey = _insuranceStateKey(vehicle.id);
    if (!enabled || expiryDate == null) {
      await NotificationService.cancel(notificationId);
      await settings.delete(stateKey);
      return;
    }

    final reminderDate = ReminderSchedulePolicy.insuranceReminderAt(
      expiryDate,
      daysBefore,
      time,
    );
    final timeOfDay = (reminderDate.hour, reminderDate.minute);
    final marker =
        '${expiryDate.year}-${expiryDate.month}-${expiryDate.day}:'
        '$daysBefore:${timeOfDay.$1}:${timeOfDay.$2}';

    await _scheduleOrNotify(
      settings: settings,
      stateKey: stateKey,
      marker: marker,
      notificationId: notificationId,
      scheduledDate: reminderDate,
      title: 'Insurance expiring soon',
      body:
          '${vehicle.name}: insurance expires on '
          '${expiryDate.year}-${expiryDate.month.toString().padLeft(2, '0')}-'
          '${expiryDate.day.toString().padLeft(2, '0')}.',
      soundEnabled: soundEnabled,
    );
  }

  static Future<void> _scheduleOrNotify({
    required Box settings,
    required String stateKey,
    required String marker,
    required int notificationId,
    required DateTime scheduledDate,
    required String title,
    required String body,
    required bool soundEnabled,
  }) async {
    if (scheduledDate.isAfter(DateTime.now())) {
      await NotificationService.scheduleNotification(
        id: notificationId,
        title: title,
        body: body,
        scheduledDate: scheduledDate,
        soundEnabled: soundEnabled,
      );
      await settings.delete(stateKey);
      return;
    }

    if (settings.get(stateKey) == marker) return;
    await NotificationService.showNotification(
      id: notificationId,
      title: title,
      body: body,
      soundEnabled: soundEnabled,
    );
    await settings.put(stateKey, marker);
  }

  static Future<void> _cancelNotifications(List<int> ids) async {
    for (final id in ids) {
      await NotificationService.cancel(id);
    }
  }

  static int _notificationId(int vehicleId, int offset) {
    if (vehicleId < 1 || vehicleId > (0x7fffffff - offset) ~/ 10) {
      throw RangeError.value(
        vehicleId,
        'vehicleId',
        'Out of notification ID range.',
      );
    }
    return vehicleId * 10 + offset;
  }

  static String _mileageStateKey(int vehicleId) =>
      'mileageReminderState:$vehicleId';
  static String _initialMileageKey(int vehicleId) =>
      'initialServiceMileage:$vehicleId';
  static String _serviceDateStateKey(int vehicleId) =>
      'serviceDateReminderState:$vehicleId';
  static String _insuranceStateKey(int vehicleId) =>
      'insuranceReminderState:$vehicleId';

  static int _asInt(Object? value, {required int fallback}) {
    return value is num ? value.toInt() : fallback;
  }

  static bool get _isPlatformSupported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);
}

class ReminderSchedulePolicy {
  static const int serviceIntervalKm = 5000;

  static int intervalMonths(Object interval) {
    return switch (interval) {
      '3 Months' => 3,
      '6 Months' => 6,
      _ => 1,
    };
  }

  static int nextServiceMileage({
    required int? latestServiceMileage,
    required int currentMileage,
    required int? savedInitialMileage,
  }) {
    if (latestServiceMileage != null) {
      return latestServiceMileage + serviceIntervalKm;
    }
    return savedInitialMileage ?? currentMileage + serviceIntervalKm;
  }

  static DateTime serviceReminderAt(DateTime serviceDate, int intervalMonths) {
    final firstOfTargetMonth = DateTime(
      serviceDate.year,
      serviceDate.month + intervalMonths,
      1,
    );
    final lastDayOfTargetMonth = DateTime(
      firstOfTargetMonth.year,
      firstOfTargetMonth.month + 1,
      0,
    ).day;
    final day = serviceDate.day < lastDayOfTargetMonth
        ? serviceDate.day
        : lastDayOfTargetMonth;
    return DateTime(firstOfTargetMonth.year, firstOfTargetMonth.month, day, 9);
  }

  static DateTime insuranceReminderAt(
    DateTime expiryDate,
    int daysBefore,
    Object time,
  ) {
    var hour = 9;
    var minute = 0;
    if (time is String) {
      final parts = time.split(':');
      if (parts.length == 2) {
        final parsedHour = int.tryParse(parts[0]);
        final parsedMinute = int.tryParse(parts[1]);
        if (parsedHour != null &&
            parsedHour >= 0 &&
            parsedHour < 24 &&
            parsedMinute != null &&
            parsedMinute >= 0 &&
            parsedMinute < 60) {
          hour = parsedHour;
          minute = parsedMinute;
        }
      }
    }

    final notifyDate = DateTime(
      expiryDate.year,
      expiryDate.month,
      expiryDate.day - daysBefore,
    );
    return DateTime(
      notifyDate.year,
      notifyDate.month,
      notifyDate.day,
      hour,
      minute,
    );
  }
}
