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
import 'package:vehiclemanager/features/notifications/notifications_screen.dart';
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
      'vehicle_notifications_test',
    );
    Hive.init(testDirectory.path);
    await Hive.openBox<VehicleModel>(HiveService.vehicleBox);
    await Hive.openBox<ServiceRecordModel>(HiveService.serviceBox);
    await Hive.openBox<FuelLogModel>(HiveService.fuelBox);
    await Hive.openBox<ReminderModel>(HiveService.reminderBox);
    await Hive.openBox(HiveService.settingsBox);
    await Hive.box<VehicleModel>(HiveService.vehicleBox).put(
      7,
      VehicleModel(
        id: 7,
        name: 'Test vehicle',
        brand: 'Brand',
        model: 'Model',
        currentMileage: 14500,
        type: 'Car',
      ),
    );
    await Hive.box<ServiceRecordModel>(HiveService.serviceBox).put(
      1,
      ServiceRecordModel(
        id: 1,
        vehicleId: 7,
        serviceType: 'Oil change',
        serviceDate: DateTime(2026, 1, 1),
        mileageAtService: 10000,
        cost: 100,
        notes: '',
      ),
    );
  });

  tearDown(() async {
    await Hive.close();
    await testDirectory.delete(recursive: true);
  });

  testWidgets('mark all as read and dismiss persist notification state', (
    tester,
  ) async {
    final controllers = _createControllers();
    addTearDown(controllers.$1.dispose);
    addTearDown(controllers.$2.dispose);
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<VehicleController>.value(
            value: controllers.$1,
          ),
          ChangeNotifierProvider<ServiceController>.value(
            value: controllers.$2,
          ),
        ],
        child: const MaterialApp(home: NotificationsScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Service Due Soon'), findsOneWidget);
    final markAllCallback = tester
        .widget<IconButton>(find.byType(IconButton).first)
        .onPressed!;
    await tester.runAsync(() async {
      await Function.apply(markAllCallback, []);
    });
    await tester.pump();
    expect(find.text('Read'), findsOneWidget);

    final dismissInkWell = tester.widget<InkWell>(
      find
          .ancestor(of: find.text('Dismiss'), matching: find.byType(InkWell))
          .first,
    );
    await tester.runAsync(() async {
      await Function.apply(dismissInkWell.onTap!, []);
    });
    await tester.pump();

    expect(find.text('All caught up!'), findsOneWidget);
    expect(
      Hive.box(HiveService.settingsBox).get('dismissedVehicleNotificationIds'),
      contains('service-due:7:1'),
    );
    expect(
      Hive.box(HiveService.settingsBox).get('readVehicleNotificationIds'),
      contains('service-due:7:1'),
    );
  });

  testWidgets('Schedule Service opens the matching vehicle service route', (
    tester,
  ) async {
    final controllers = _createControllers();
    addTearDown(controllers.$1.dispose);
    addTearDown(controllers.$2.dispose);
    final router = GoRouter(
      initialLocation: '/notifications',
      routes: [
        GoRoute(
          path: '/notifications',
          builder: (context, state) => const NotificationsScreen(),
        ),
        GoRoute(
          path: '/add-service/:vehicleId',
          builder: (context, state) => Scaffold(
            body: Text('Schedule for ${state.pathParameters['vehicleId']}'),
          ),
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<VehicleController>.value(
            value: controllers.$1,
          ),
          ChangeNotifierProvider<ServiceController>.value(
            value: controllers.$2,
          ),
        ],
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Schedule Service'));
    await tester.pumpAndSettle();

    expect(find.text('Schedule for 7'), findsOneWidget);
  });
}

(VehicleController, ServiceController) _createControllers() {
  return (VehicleController(), ServiceController());
}
