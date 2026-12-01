import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:vehiclemanager/core/services/notification_service.dart';
import 'package:vehiclemanager/core/services/reminder_scheduler.dart';
import 'package:vehiclemanager/data/local_db/hive_service.dart';
import 'package:vehiclemanager/data/models/fuel_log_model.dart';
import 'package:vehiclemanager/data/models/reminder_model.dart';
import 'package:vehiclemanager/data/models/service_record_model.dart';
import 'package:vehiclemanager/data/models/vehicle_model.dart';

void main() {
  const notificationChannel = MethodChannel(
    'dexterous.com/flutter/local_notifications',
  );
  late Directory testDirectory;
  late List<MethodCall> methodCalls;
  TargetPlatform? previousPlatform;

  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    if (!Hive.isAdapterRegistered(VehicleModelAdapter().typeId)) {
      Hive.registerAdapter(VehicleModelAdapter());
    }
    if (!Hive.isAdapterRegistered(ServiceRecordModelAdapter().typeId)) {
      Hive.registerAdapter(ServiceRecordModelAdapter());
    }
    if (!Hive.isAdapterRegistered(FuelLogModelAdapter().typeId)) {
      Hive.registerAdapter(FuelLogModelAdapter());
    }
    if (!Hive.isAdapterRegistered(ReminderModelAdapter().typeId)) {
      Hive.registerAdapter(ReminderModelAdapter());
    }
  });

  setUp(() async {
    previousPlatform = debugDefaultTargetPlatformOverride;
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    methodCalls = [];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(notificationChannel, (call) async {
          methodCalls.add(call);
          if (call.method == 'initialize' ||
              call.method == 'requestNotificationsPermission' ||
              call.method == 'requestExactAlarmsPermission') {
            return true;
          }
          return null;
        });

    testDirectory = await Directory.systemTemp.createTemp(
      'reminder_scheduler_test',
    );
    Hive.init(testDirectory.path);
    await Hive.openBox<VehicleModel>(HiveService.vehicleBox);
    await Hive.openBox<ServiceRecordModel>(HiveService.serviceBox);
    await Hive.openBox<FuelLogModel>(HiveService.fuelBox);
    await Hive.openBox<ReminderModel>(HiveService.reminderBox);
    await Hive.openBox(HiveService.settingsBox);
    await NotificationService.init();
  });

  tearDown(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(notificationChannel, null);
    await Hive.close();
    debugDefaultTargetPlatformOverride = previousPlatform;
    await testDirectory.delete(recursive: true);
  });

  test(
    'requests notification and exact-alarm permissions on Android',
    () async {
      expect(await NotificationService.requestPermissions(), isTrue);
      expect(
        methodCalls.map((call) => call.method),
        containsAll([
          'requestNotificationsPermission',
          'requestExactAlarmsPermission',
        ]),
      );
    },
  );

  test(
    'skips notification plugin initialization on desktop platforms',
    () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.windows;
      methodCalls.clear();

      await NotificationService.init();

      expect(methodCalls, isEmpty);
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
    },
  );

  test(
    'schedules service-date and insurance reminders and shows mileage alert',
    () async {
      final settings = Hive.box(HiveService.settingsBox);
      await settings.put('serviceByKmEnabled', true);
      await settings.put('serviceByKmDistance', 500);
      await settings.put('serviceByDateEnabled', true);
      await settings.put('serviceByDateInterval', '1 Month');
      await settings.put('insuranceEnabled', true);
      await settings.put('insuranceDaysBefore', 30);
      await settings.put('insuranceTime', '08:30');
      await settings.put('pushEnabled', true);
      await settings.put('soundEnabled', false);

      await Hive.box<VehicleModel>(HiveService.vehicleBox).put(
        1,
        VehicleModel(
          id: 1,
          name: 'Test vehicle',
          brand: 'Brand',
          model: 'Model',
          currentMileage: 15000,
          type: 'Car',
          insuranceExpiryDate: DateTime(2030, 5, 20),
        ),
      );
      await Hive.box<ServiceRecordModel>(HiveService.serviceBox).put(
        1,
        ServiceRecordModel(
          id: 1,
          vehicleId: 1,
          serviceType: 'Oil change',
          serviceDate: DateTime(2030, 1, 31),
          mileageAtService: 10000,
          cost: 100,
          notes: '',
        ),
      );

      await ReminderScheduler.syncAll();

      expect(
        methodCalls.where((call) => call.method == 'zonedSchedule'),
        hasLength(2),
      );
      expect(methodCalls.where((call) => call.method == 'show'), hasLength(1));

      await settings.put('pushEnabled', false);
      await ReminderScheduler.syncAll();
      expect(
        methodCalls.where((call) => call.method == 'cancel'),
        hasLength(3),
      );
    },
  );
}
