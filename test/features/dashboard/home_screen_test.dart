import 'dart:io';

import 'package:flutter/material.dart';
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
import 'package:vehiclemanager/features/dashboard/home_screen.dart';
import 'package:vehiclemanager/features/service/service_controller.dart';
import 'package:vehiclemanager/features/vehicles/vehicle_controller.dart';

void main() {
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
    testDirectory = await Directory.systemTemp.createTemp(
      'vehicle_dashboard_test',
    );
    Hive.init(testDirectory.path);
    await Hive.openBox<VehicleModel>(HiveService.vehicleBox);
    await Hive.openBox<ServiceRecordModel>(HiveService.serviceBox);
    await Hive.openBox<FuelLogModel>(HiveService.fuelBox);
    await Hive.openBox<ReminderModel>(HiveService.reminderBox);
    await Hive.openBox(HiveService.settingsBox);
    await _addVehicle(1);
    await _addVehicle(2);
  });

  tearDown(() async {
    await Hive.close();
    await testDirectory.delete(recursive: true);
  });

  testWidgets('Add Fuel opens the add form for the only vehicle', (
    tester,
  ) async {
    await tester.runAsync(
      () => Hive.box<VehicleModel>(HiveService.vehicleBox).delete(2),
    );
    await _pumpDashboard(tester);

    await tester.tap(find.text('Add Fuel'));
    await tester.pumpAndSettle();

    expect(find.text('Add Fuel for vehicle 1'), findsOneWidget);
  });

  testWidgets('Add Fuel selection opens the form for the selected vehicle', (
    tester,
  ) async {
    await _pumpDashboard(tester);

    await tester.tap(find.text('Add Fuel'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Brand 2').last);
    await tester.pumpAndSettle();

    expect(find.text('Add Fuel for vehicle 2'), findsOneWidget);
  });
}

Future<void> _addVehicle(int id) {
  return Hive.box<VehicleModel>(HiveService.vehicleBox).put(
    id,
    VehicleModel(
      id: id,
      name: 'Vehicle $id',
      brand: 'Brand',
      model: '$id',
      currentMileage: 10000,
      type: 'Car',
    ),
  );
}

Future<void> _pumpDashboard(WidgetTester tester) async {
  final vehicleController = VehicleController();
  final serviceController = ServiceController();
  addTearDown(vehicleController.dispose);
  addTearDown(serviceController.dispose);
  final router = GoRouter(
    initialLocation: '/',
    routes: [
      GoRoute(path: '/', builder: (context, state) => const HomeScreen()),
      GoRoute(
        path: '/add-fuel/:vehicleId',
        builder: (context, state) => Scaffold(
          body: Text(
            'Add Fuel for vehicle ${state.pathParameters['vehicleId']}',
          ),
        ),
      ),
    ],
  );
  addTearDown(router.dispose);

  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider<VehicleController>.value(
          value: vehicleController,
        ),
        ChangeNotifierProvider<ServiceController>.value(
          value: serviceController,
        ),
      ],
      child: MaterialApp.router(routerConfig: router),
    ),
  );
  await tester.pumpAndSettle();
}
