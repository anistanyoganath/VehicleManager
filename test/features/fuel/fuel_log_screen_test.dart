import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:hive/hive.dart';
import 'package:provider/provider.dart';
import 'package:vehiclemanager/data/local_db/hive_service.dart';
import 'package:vehiclemanager/data/models/fuel_log_model.dart';
import 'package:vehiclemanager/data/models/reminder_model.dart';
import 'package:vehiclemanager/data/models/service_record_model.dart';
import 'package:vehiclemanager/data/models/vehicle_model.dart';
import 'package:vehiclemanager/core/utils/ads/ads_manager.dart';
import 'package:vehiclemanager/features/fuel/fuel_controller.dart';
import 'package:vehiclemanager/features/fuel/fuel_log_screen.dart';

void main() {
  const notificationChannel = MethodChannel(
    'dexterous.com/flutter/local_notifications',
  );
  late Directory testDirectory;

  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    AdsManager().setPro(true);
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
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(notificationChannel, (call) async => null);
    testDirectory = await Directory.systemTemp.createTemp(
      'vehicle_fuel_history_test',
    );
    Hive.init(testDirectory.path);
    await Hive.openBox<VehicleModel>(HiveService.vehicleBox);
    await Hive.openBox<ServiceRecordModel>(HiveService.serviceBox);
    await Hive.openBox<FuelLogModel>(HiveService.fuelBox);
    await Hive.openBox<ReminderModel>(HiveService.reminderBox);
    await Hive.openBox(HiveService.settingsBox);
  });

  tearDown(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(notificationChannel, null);
    await Hive.close();
    await testDirectory.delete(recursive: true);
  });

  testWidgets('fuel history passes the selected record to its edit route', (
    tester,
  ) async {
    final controller = FuelController();
    addTearDown(controller.dispose);
    final fuelLog = await tester.runAsync(_fuelLog);
    await tester.runAsync(() => controller.addFuelLog(fuelLog!));

    final router = GoRouter(
      initialLocation: '/fuel-log/7',
      routes: [
        GoRoute(
          path: '/fuel-log/:vehicleId',
          builder: (context, state) => const FuelLogScreen(vehicleId: 7),
        ),
        GoRoute(
          path: '/add-fuel/:vehicleId',
          builder: (context, state) {
            final extra = state.extra;
            return Scaffold(
              body: Text(
                extra is FuelLogModel ? 'Editing ${extra.id}' : 'Missing',
              ),
            );
          },
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(
      ChangeNotifierProvider<FuelController>.value(
        value: controller,
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Fuel entry actions'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();

    expect(find.text('Editing 1'), findsOneWidget);
  });

  testWidgets('fuel history asks for confirmation before deleting an entry', (
    tester,
  ) async {
    final controller = FuelController();
    addTearDown(controller.dispose);
    final fuelLog = await tester.runAsync(_fuelLog);
    await tester.runAsync(() => controller.addFuelLog(fuelLog!));

    await tester.pumpWidget(
      ChangeNotifierProvider<FuelController>.value(
        value: controller,
        child: const MaterialApp(home: FuelLogScreen(vehicleId: 7)),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Fuel entry actions'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text('Cancel'),
      ),
    );
    await tester.pumpAndSettle();

    expect(controller.getFuelLogsByVehicleId(7), hasLength(1));
  });
}

Future<FuelLogModel> _fuelLog() async {
  final vehicle = VehicleModel(
    id: 7,
    name: 'Test vehicle',
    brand: 'Brand',
    model: 'Model',
    currentMileage: 12500,
    type: 'Car',
  );
  await Hive.box<VehicleModel>(HiveService.vehicleBox).put(vehicle.id, vehicle);
  return FuelLogModel(
    id: 1,
    vehicleId: vehicle.id,
    date: DateTime(2026, 11, 16),
    amountOfFuel: 10,
    price: 20,
    mileage: 12500,
    fuelType: 'Regular',
  );
}
