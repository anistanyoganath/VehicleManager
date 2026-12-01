import 'dart:math' as math;

import 'package:hive/hive.dart';
import 'package:vehiclemanager/data/local_db/hive_service.dart';
import '../models/fuel_log_model.dart';
import '../models/reminder_model.dart';
import '../models/service_record_model.dart';
import '../models/vehicle_model.dart';

class VehicleRepository {
  late final Box<VehicleModel> _vehicleBox;
  late final Box<ServiceRecordModel> _serviceBox;
  late final Box<FuelLogModel> _fuelBox;
  late final Box<ReminderModel> _reminderBox;
  late final Box _settingsBox;
  late int _nextVehicleId;

  VehicleRepository() {
    _vehicleBox = Hive.box<VehicleModel>(HiveService.vehicleBox);
    _serviceBox = Hive.box<ServiceRecordModel>(HiveService.serviceBox);
    _fuelBox = Hive.box<FuelLogModel>(HiveService.fuelBox);
    _reminderBox = Hive.box<ReminderModel>(HiveService.reminderBox);
    _settingsBox = Hive.box(HiveService.settingsBox);

    final storedNextId = _settingsBox.get('nextVehicleId', defaultValue: 1);
    final highestReferencedId = [
      ..._vehicleBox.keys.whereType<int>(),
      ..._serviceBox.values.map((record) => record.vehicleId),
      ..._fuelBox.values.map((record) => record.vehicleId),
      ..._reminderBox.values.map((record) => record.vehicleId),
    ].fold<int>(0, math.max);
    _nextVehicleId = math.max(
      storedNextId is int && storedNextId > 0 ? storedNextId : 1,
      highestReferencedId + 1,
    );
  }

  List<VehicleModel> getAllVehicles() {
    return _vehicleBox.values.toList();
  }

  VehicleModel? getVehicleById(int id) {
    return _vehicleBox.get(id);
  }

  Future<void> addVehicle(VehicleModel vehicle) async {
    _validateVehicle(vehicle);
    if (_vehicleBox.containsKey(vehicle.id)) {
      throw StateError('A vehicle with ID ${vehicle.id} already exists.');
    }
    if (hasDuplicateVehicle(
      name: vehicle.name,
      brand: vehicle.brand,
      model: vehicle.model,
      type: vehicle.type,
    )) {
      throw DuplicateVehicleException();
    }

    _nextVehicleId = math.max(_nextVehicleId, vehicle.id + 1);
    await _settingsBox.put('nextVehicleId', _nextVehicleId);
    await _vehicleBox.put(vehicle.id, vehicle);
  }

  Future<void> updateVehicle(VehicleModel vehicle) async {
    _validateVehicle(vehicle);
    if (hasDuplicateVehicle(
      name: vehicle.name,
      brand: vehicle.brand,
      model: vehicle.model,
      type: vehicle.type,
      excludingVehicleId: vehicle.id,
    )) {
      throw DuplicateVehicleException();
    }
    await _vehicleBox.put(vehicle.id, vehicle);
  }

  bool hasDuplicateVehicle({
    required String name,
    required String brand,
    required String model,
    required String type,
    int? excludingVehicleId,
  }) {
    final normalizedName = _normalize(name);
    final normalizedBrand = _normalize(brand);
    final normalizedModel = _normalize(model);
    final normalizedType = _normalize(type);

    return _vehicleBox.values.any(
      (vehicle) =>
          vehicle.id != excludingVehicleId &&
          _normalize(vehicle.name) == normalizedName &&
          _normalize(vehicle.brand) == normalizedBrand &&
          _normalize(vehicle.model) == normalizedModel &&
          _normalize(vehicle.type) == normalizedType,
    );
  }

  Future<void> deleteVehicle(int id) async {
    final serviceIds = _serviceBox
        .toMap()
        .entries
        .where((entry) => entry.value.vehicleId == id)
        .map((entry) => entry.key)
        .toList();
    final fuelIds = _fuelBox
        .toMap()
        .entries
        .where((entry) => entry.value.vehicleId == id)
        .map((entry) => entry.key)
        .toList();
    final reminderIds = _reminderBox
        .toMap()
        .entries
        .where((entry) => entry.value.vehicleId == id)
        .map((entry) => entry.key)
        .toList();

    await _serviceBox.deleteAll(serviceIds);
    await _fuelBox.deleteAll(fuelIds);
    await _reminderBox.deleteAll(reminderIds);
    await _vehicleBox.delete(id);
  }

  int getNextId() {
    return _nextVehicleId++;
  }

  Future<void> updateMileageIfHigher(int vehicleId, int mileage) async {
    if (mileage < 0) {
      throw ArgumentError.value(mileage, 'mileage', 'Must not be negative.');
    }

    final vehicle = _vehicleBox.get(vehicleId);
    if (vehicle == null) {
      throw StateError('Vehicle $vehicleId does not exist.');
    }
    if (mileage > vehicle.currentMileage) {
      await updateVehicle(vehicle.copyWith(currentMileage: mileage));
    }
  }

  void _validateVehicle(VehicleModel vehicle) {
    if (vehicle.id < 1) {
      throw ArgumentError.value(vehicle.id, 'vehicle.id', 'Must be positive.');
    }
    if (vehicle.currentMileage < 0) {
      throw ArgumentError.value(
        vehicle.currentMileage,
        'vehicle.currentMileage',
        'Must not be negative.',
      );
    }
  }

  String _normalize(String value) =>
      value.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
}

class DuplicateVehicleException extends StateError {
  DuplicateVehicleException()
    : super('A vehicle with the same name, brand, model, and type exists.');
}
