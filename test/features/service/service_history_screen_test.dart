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
import 'package:vehiclemanager/features/service/service_controller.dart';
import 'package:vehiclemanager/features/service/service_history_screen.dart';

void main() {
  const notificationChannel = MethodChannel(
    'dexterous.com/flutter/local_notifications',
  );
  late Directory testDirectory;

  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    if (!Hive.isAdapterRegistered(1)) {
      Hive.registerAdapter(ServiceRecordModelAdapter());
    }
    if (!Hive.isAdapterRegistered(VehicleModelAdapter().typeId)) {
      Hive.registerAdapter(VehicleModelAdapter());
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
      'vehicle_service_history_test',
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

  testWidgets('service history updates when a service is added', (
    tester,
  ) async {
    await tester.runAsync(
      () => Hive.box<VehicleModel>(HiveService.vehicleBox).put(
        7,
        VehicleModel(
          id: 7,
          name: 'Test vehicle',
          brand: 'Brand',
          model: 'Model',
          currentMileage: 12000,
          type: 'Car',
        ),
      ),
    );
    final serviceController = ServiceController();
    addTearDown(serviceController.dispose);

    await tester.pumpWidget(
      ChangeNotifierProvider<ServiceController>.value(
        value: serviceController,
        child: const MaterialApp(home: ServiceHistoryScreen(vehicleId: 7)),
      ),
    );
    expect(find.text('No service records yet'), findsOneWidget);

    await tester.runAsync(
      () => serviceController.addService(
        ServiceRecordModel(
          id: serviceController.getNextId(),
          vehicleId: 7,
          serviceType: 'Oil change',
          serviceDate: DateTime(2026, 11, 16),
          mileageAtService: 12500,
          cost: 4500,
          notes: 'Changed engine oil',
        ),
      ),
    );
    await tester.pump();

    expect(find.text('Oil change'), findsOneWidget);
    expect(find.textContaining('12500 km'), findsOneWidget);
    expect(find.text('Changed engine oil'), findsOneWidget);
  });

  testWidgets('service history opens an edit route with the selected record', (
    tester,
  ) async {
    await tester.runAsync(
      () => Hive.box<VehicleModel>(HiveService.vehicleBox).put(
        7,
        VehicleModel(
          id: 7,
          name: 'Test vehicle',
          brand: 'Brand',
          model: 'Model',
          currentMileage: 12000,
          type: 'Car',
        ),
      ),
    );
    final serviceController = ServiceController();
    addTearDown(serviceController.dispose);
    final service = ServiceRecordModel(
      id: 1,
      vehicleId: 7,
      serviceType: 'Oil change',
      serviceDate: DateTime(2026, 11, 16),
      mileageAtService: 12500,
      cost: 4500,
      notes: '',
    );
    await tester.runAsync(() => serviceController.addService(service));

    final router = GoRouter(
      initialLocation: '/service-history/7',
      routes: [
        GoRoute(
          path: '/service-history/:vehicleId',
          builder: (context, state) => const ServiceHistoryScreen(vehicleId: 7),
        ),
        GoRoute(
          path: '/add-service/:vehicleId',
          builder: (context, state) {
            final extra = state.extra;
            return Scaffold(
              body: Text(
                extra is ServiceRecordModel ? 'Editing ${extra.id}' : 'Missing',
              ),
            );
          },
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ChangeNotifierProvider<ServiceController>.value(
        value: serviceController,
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Service record actions'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();

    expect(find.text('Editing 1'), findsOneWidget);
  });
}
