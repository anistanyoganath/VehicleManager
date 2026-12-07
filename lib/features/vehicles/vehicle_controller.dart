import 'dart:async';

import 'package:flutter/material.dart';
import 'package:hive/hive.dart';
import '../../core/services/reminder_scheduler.dart';
import '../../data/local_db/hive_service.dart';
import '../../data/repositories/vehicle_repository.dart';
import '../../data/models/vehicle_model.dart';

class VehicleController with ChangeNotifier {
  final VehicleRepository _repository = VehicleRepository();
  List<VehicleModel> _vehicles = [];
  late final StreamSubscription<BoxEvent> _vehicleChanges;

  List<VehicleModel> get vehicles => _vehicles;

  VehicleController() {
    loadVehicles();
    _vehicleChanges = Hive.box<VehicleModel>(
      HiveService.vehicleBox,
    ).watch().listen((_) => loadVehicles());
  }

  void loadVehicles() {
    _vehicles = _repository.getAllVehicles();
    notifyListeners();
  }

  Future<void> addVehicle(VehicleModel vehicle) async {
    await _repository.addVehicle(vehicle);
    loadVehicles();
    await ReminderScheduler.syncVehicle(vehicle);
  }

  Future<void> updateVehicle(VehicleModel vehicle) async {
    await _repository.updateVehicle(vehicle);
    loadVehicles();
    await ReminderScheduler.syncVehicle(vehicle);
  }

  Future<void> deleteVehicle(int id) async {
    await ReminderScheduler.cancelVehicle(id);
    await _repository.deleteVehicle(id);
    loadVehicles();
  }

  int getNextId() {
    return _repository.getNextId();
  }

  VehicleModel? getVehicleById(int id) {
    return _repository.getVehicleById(id);
  }

  bool hasDuplicateVehicle({
    required String name,
    required String brand,
    required String model,
    required String type,
    int? excludingVehicleId,
  }) {
    return _repository.hasDuplicateVehicle(
      name: name,
      brand: brand,
      model: model,
      type: type,
      excludingVehicleId: excludingVehicleId,
    );
  }

  @override
  void dispose() {
    _vehicleChanges.cancel();
    super.dispose();
  }
}
