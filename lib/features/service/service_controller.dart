import 'package:flutter/material.dart';
import '../../core/services/reminder_scheduler.dart';
import '../../data/repositories/service_repository.dart';
import '../../data/repositories/vehicle_repository.dart';
import '../../data/models/service_record_model.dart';

class ServiceController with ChangeNotifier {
  final ServiceRepository _repository = ServiceRepository();
  final VehicleRepository _vehicleRepository = VehicleRepository();
  List<ServiceRecordModel> _services = [];

  List<ServiceRecordModel> get services => _services;

  ServiceController() {
    loadServices();
  }

  void loadServices() {
    _services = _repository.getAllServices();
    notifyListeners();
  }

  List<ServiceRecordModel> getServicesByVehicleId(int vehicleId) {
    return _repository.getServicesByVehicleId(vehicleId);
  }

  Future<void> addService(ServiceRecordModel service) async {
    if (service.mileageAtService < 0) {
      throw ArgumentError.value(
        service.mileageAtService,
        'service.mileageAtService',
        'Must not be negative.',
      );
    }
    if (_vehicleRepository.getVehicleById(service.vehicleId) == null) {
      throw StateError('Vehicle ${service.vehicleId} does not exist.');
    }
    await _repository.addService(service);
    await _vehicleRepository.updateMileageIfHigher(
      service.vehicleId,
      service.mileageAtService,
    );
    loadServices();
    await ReminderScheduler.syncVehicleById(service.vehicleId);
  }

  Future<void> updateService(ServiceRecordModel service) async {
    if (service.mileageAtService < 0) {
      throw ArgumentError.value(
        service.mileageAtService,
        'service.mileageAtService',
        'Must not be negative.',
      );
    }
    if (_vehicleRepository.getVehicleById(service.vehicleId) == null) {
      throw StateError('Vehicle ${service.vehicleId} does not exist.');
    }
    await _repository.updateService(service);
    await _vehicleRepository.updateMileageIfHigher(
      service.vehicleId,
      service.mileageAtService,
    );
    loadServices();
    await ReminderScheduler.syncVehicleById(service.vehicleId);
  }

  Future<void> deleteService(int id) async {
    final service = _repository.getServiceById(id);
    await _repository.deleteService(id);
    loadServices();
    if (service != null) {
      await ReminderScheduler.syncVehicleById(service.vehicleId);
    }
  }

  int getNextId() {
    return _repository.getNextId();
  }
}
