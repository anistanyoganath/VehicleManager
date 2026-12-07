import 'package:flutter/material.dart';
import '../../core/services/reminder_scheduler.dart';
import '../../data/repositories/vehicle_repository.dart';
import '../../data/repositories/fuel_repository.dart';
import '../../data/models/fuel_log_model.dart';

class FuelController with ChangeNotifier {
  final FuelRepository _repository = FuelRepository();
  final VehicleRepository _vehicleRepository = VehicleRepository();
  List<FuelLogModel> _fuelLogs = [];

  List<FuelLogModel> get fuelLogs => _fuelLogs;

  FuelController() {
    loadFuelLogs();
  }

  void loadFuelLogs() {
    _fuelLogs = _repository.getAllFuelLogs();
    notifyListeners();
  }

  List<FuelLogModel> getFuelLogsByVehicleId(int vehicleId) {
    return _repository.getFuelLogsByVehicleId(vehicleId);
  }

  Future<void> addFuelLog(FuelLogModel fuelLog) async {
    if (fuelLog.mileage < 0) {
      throw ArgumentError.value(
        fuelLog.mileage,
        'fuelLog.mileage',
        'Must not be negative.',
      );
    }
    if (_vehicleRepository.getVehicleById(fuelLog.vehicleId) == null) {
      throw StateError('Vehicle ${fuelLog.vehicleId} does not exist.');
    }
    await _repository.addFuelLog(fuelLog);
    await _vehicleRepository.updateMileageIfHigher(
      fuelLog.vehicleId,
      fuelLog.mileage,
    );
    loadFuelLogs();
    await ReminderScheduler.syncVehicleById(fuelLog.vehicleId);
  }

  Future<void> updateFuelLog(FuelLogModel fuelLog) async {
    if (fuelLog.mileage < 0) {
      throw ArgumentError.value(
        fuelLog.mileage,
        'fuelLog.mileage',
        'Must not be negative.',
      );
    }
    if (_vehicleRepository.getVehicleById(fuelLog.vehicleId) == null) {
      throw StateError('Vehicle ${fuelLog.vehicleId} does not exist.');
    }
    await _repository.updateFuelLog(fuelLog);
    await _vehicleRepository.updateMileageIfHigher(
      fuelLog.vehicleId,
      fuelLog.mileage,
    );
    loadFuelLogs();
    await ReminderScheduler.syncVehicleById(fuelLog.vehicleId);
  }

  Future<void> deleteFuelLog(int id) async {
    await _repository.deleteFuelLog(id);
    loadFuelLogs();
  }

  int getNextId() {
    return _repository.getNextId();
  }
}
