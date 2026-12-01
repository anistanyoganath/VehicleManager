import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:vehiclemanager/data/local_db/hive_service.dart';
import 'package:vehiclemanager/data/models/fuel_log_model.dart';
import 'package:vehiclemanager/data/models/reminder_model.dart';
import 'package:vehiclemanager/data/models/service_record_model.dart';
import 'package:vehiclemanager/data/models/vehicle_model.dart';
import 'package:vehiclemanager/data/repositories/vehicle_repository.dart';
import 'package:vehiclemanager/features/fuel/fuel_controller.dart';
import 'package:vehiclemanager/features/service/service_controller.dart';

void main() {
  late Directory testDirectory;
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
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    testDirectory = await Directory.systemTemp.createTemp(
      'vehicle_integrity_test',
    );
    Hive.init(testDirectory.path);
    await Hive.openBox<VehicleModel>(HiveService.vehicleBox);
    await Hive.openBox<ServiceRecordModel>(HiveService.serviceBox);
    await Hive.openBox<FuelLogModel>(HiveService.fuelBox);
    await Hive.openBox<ReminderModel>(HiveService.reminderBox);
    await Hive.openBox(HiveService.settingsBox);
  });

  tearDown(() async {
    await Hive.close();
    debugDefaultTargetPlatformOverride = previousPlatform;
    await testDirectory.delete(recursive: true);
  });

  test(
    'deleting a vehicle removes related records and IDs stay monotonic',
    () async {
      final repository = VehicleRepository();
      final vehicleId = repository.getNextId();
      await repository.addVehicle(_vehicle(vehicleId));

      await Hive.box<ServiceRecordModel>(HiveService.serviceBox).put(
        1,
        ServiceRecordModel(
          id: 1,
          vehicleId: vehicleId,
          serviceType: 'Oil change',
          serviceDate: DateTime(2026, 1, 1),
          mileageAtService: 12000,
          cost: 100,
          notes: '',
        ),
      );
      await Hive.box<FuelLogModel>(HiveService.fuelBox).put(
        1,
        FuelLogModel(
          id: 1,
          vehicleId: vehicleId,
          date: DateTime(2026, 1, 2),
          amountOfFuel: 10,
          price: 20,
          mileage: 12000,
          fuelType: 'Regular',
        ),
      );
      await Hive.box<ReminderModel>(HiveService.reminderBox).put(
        1,
        ReminderModel(
          id: 1,
          vehicleId: vehicleId,
          type: 'date',
          expiryDate: DateTime(2026, 2, 1),
          reminderBeforeDays: 1,
          description: 'Inspection',
        ),
      );

      await repository.deleteVehicle(vehicleId);

      expect(
        Hive.box<VehicleModel>(HiveService.vehicleBox).containsKey(vehicleId),
        isFalse,
      );
      expect(
        Hive.box<ServiceRecordModel>(HiveService.serviceBox).values,
        isEmpty,
      );
      expect(Hive.box<FuelLogModel>(HiveService.fuelBox).values, isEmpty);
      expect(Hive.box<ReminderModel>(HiveService.reminderBox).values, isEmpty);
      expect(repository.getNextId(), greaterThan(vehicleId));

      await Hive.close();
      Hive.init(testDirectory.path);
      await Hive.openBox<VehicleModel>(HiveService.vehicleBox);
      await Hive.openBox<ServiceRecordModel>(HiveService.serviceBox);
      await Hive.openBox<FuelLogModel>(HiveService.fuelBox);
      await Hive.openBox<ReminderModel>(HiveService.reminderBox);
      await Hive.openBox(HiveService.settingsBox);

      expect(VehicleRepository().getNextId(), greaterThan(vehicleId));
    },
  );

  test('fuel and service readings raise mileage but never lower it', () async {
    final vehicleRepository = VehicleRepository();
    final vehicleId = vehicleRepository.getNextId();
    await vehicleRepository.addVehicle(_vehicle(vehicleId, mileage: 10000));

    final serviceController = ServiceController();
    final fuelController = FuelController();
    addTearDown(serviceController.dispose);
    addTearDown(fuelController.dispose);

    await serviceController.addService(
      ServiceRecordModel(
        id: serviceController.getNextId(),
        vehicleId: vehicleId,
        serviceType: 'Oil change',
        serviceDate: DateTime(2026, 5, 1),
        mileageAtService: 12000,
        cost: 100,
        notes: '',
      ),
    );
    expect(vehicleRepository.getVehicleById(vehicleId)?.currentMileage, 12000);

    await serviceController.addService(
      ServiceRecordModel(
        id: serviceController.getNextId(),
        vehicleId: vehicleId,
        serviceType: 'Backdated repair',
        serviceDate: DateTime(2026, 4, 1),
        mileageAtService: 11500,
        cost: 50,
        notes: '',
      ),
    );
    expect(vehicleRepository.getVehicleById(vehicleId)?.currentMileage, 12000);

    final fuelLog = FuelLogModel(
      id: fuelController.getNextId(),
      vehicleId: vehicleId,
      date: DateTime(2026, 6, 1),
      amountOfFuel: 10,
      price: 20,
      mileage: 13000,
      fuelType: 'Regular',
    );
    await fuelController.addFuelLog(fuelLog);
    expect(vehicleRepository.getVehicleById(vehicleId)?.currentMileage, 13000);

    await fuelController.updateFuelLog(fuelLog.copyWith(mileage: 11000));
    expect(vehicleRepository.getVehicleById(vehicleId)?.currentMileage, 13000);
  });

  test('fuel and service records can be edited and deleted', () async {
    final vehicleRepository = VehicleRepository();
    final vehicleId = vehicleRepository.getNextId();
    await vehicleRepository.addVehicle(_vehicle(vehicleId));
    final fuelController = FuelController();
    final serviceController = ServiceController();
    addTearDown(fuelController.dispose);
    addTearDown(serviceController.dispose);

    final fuelLog = FuelLogModel(
      id: fuelController.getNextId(),
      vehicleId: vehicleId,
      date: DateTime(2026, 6, 1),
      amountOfFuel: 10,
      price: 20,
      mileage: 12000,
      fuelType: 'Regular',
    );
    await fuelController.addFuelLog(fuelLog);
    await fuelController.updateFuelLog(fuelLog.copyWith(price: 25));
    expect(fuelController.getFuelLogsByVehicleId(vehicleId).single.price, 25);
    await fuelController.deleteFuelLog(fuelLog.id);
    expect(fuelController.getFuelLogsByVehicleId(vehicleId), isEmpty);

    final service = ServiceRecordModel(
      id: serviceController.getNextId(),
      vehicleId: vehicleId,
      serviceType: 'Oil change',
      serviceDate: DateTime(2026, 6, 1),
      mileageAtService: 12000,
      cost: 100,
      notes: '',
    );
    await serviceController.addService(service);
    await serviceController.updateService(service.copyWith(cost: 125));
    expect(
      serviceController.getServicesByVehicleId(vehicleId).single.cost,
      125,
    );
    await serviceController.deleteService(service.id);
    expect(serviceController.getServicesByVehicleId(vehicleId), isEmpty);
  });

  test(
    'negative mileage is rejected without changing vehicle mileage',
    () async {
      final repository = VehicleRepository();
      final vehicleId = repository.getNextId();
      await repository.addVehicle(_vehicle(vehicleId, mileage: 10000));
      final fuelController = FuelController();
      addTearDown(fuelController.dispose);

      await expectLater(
        fuelController.addFuelLog(
          FuelLogModel(
            id: fuelController.getNextId(),
            vehicleId: vehicleId,
            date: DateTime(2026, 6, 1),
            amountOfFuel: 10,
            price: 20,
            mileage: -1,
            fuelType: 'Regular',
          ),
        ),
        throwsArgumentError,
      );
      expect(repository.getVehicleById(vehicleId)?.currentMileage, 10000);
    },
  );

  test(
    'duplicate identity is normalized and excludes the edited vehicle',
    () async {
      final repository = VehicleRepository();
      await repository.addVehicle(
        VehicleModel(
          id: 1,
          name: 'Daily  Driver',
          brand: 'Brand',
          model: 'Model',
          currentMileage: 10000,
          type: 'Car',
        ),
      );

      await expectLater(
        repository.addVehicle(
          VehicleModel(
            id: 2,
            name: ' daily driver ',
            brand: ' BRAND ',
            model: 'model',
            currentMileage: 20000,
            type: 'car',
          ),
        ),
        throwsA(isA<DuplicateVehicleException>()),
      );

      await expectLater(
        repository.updateVehicle(
          VehicleModel(
            id: 1,
            name: 'DAILY DRIVER',
            brand: 'brand',
            model: 'MODEL',
            currentMileage: 11000,
            type: 'CAR',
          ),
        ),
        completes,
      );
    },
  );

  test('vehicle photo bytes persist through Hive serialization', () async {
    final repository = VehicleRepository();
    final photo = Uint8List.fromList([0, 1, 2, 255]);
    await repository.addVehicle(_vehicle(1).copyWith(photoBytes: photo));

    await Hive.close();
    Hive.init(testDirectory.path);
    await Hive.openBox<VehicleModel>(HiveService.vehicleBox);
    await Hive.openBox<ServiceRecordModel>(HiveService.serviceBox);
    await Hive.openBox<FuelLogModel>(HiveService.fuelBox);
    await Hive.openBox<ReminderModel>(HiveService.reminderBox);
    await Hive.openBox(HiveService.settingsBox);

    expect(
      VehicleRepository().getVehicleById(1)?.photoBytes,
      orderedEquals(photo),
    );
  });
}

VehicleModel _vehicle(int id, {int mileage = 12000}) {
  return VehicleModel(
    id: id,
    name: 'Test vehicle',
    brand: 'Brand',
    model: 'Model',
    currentMileage: mileage,
    type: 'Car',
  );
}
