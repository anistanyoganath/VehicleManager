import 'dart:typed_data';

import 'package:hive/hive.dart';

part 'vehicle_model.g.dart';

@HiveType(typeId: 0)
class VehicleModel {
  @HiveField(0)
  final int id;

  @HiveField(1)
  final String name;

  @HiveField(2)
  final String brand;

  @HiveField(3)
  final String model;

  @HiveField(4)
  final int currentMileage;

  @HiveField(5)
  final String type;

  @HiveField(6)
  final DateTime? insuranceExpiryDate;

  @HiveField(7)
  final Uint8List? photoBytes;

  VehicleModel({
    required this.id,
    required this.name,
    required this.brand,
    required this.model,
    required this.currentMileage,
    required this.type,
    this.insuranceExpiryDate,
    this.photoBytes,
  });

  VehicleModel copyWith({
    int? id,
    String? name,
    String? brand,
    String? model,
    int? currentMileage,
    String? type,
    DateTime? insuranceExpiryDate,
    bool clearInsuranceExpiryDate = false,
    Uint8List? photoBytes,
    bool clearPhoto = false,
  }) {
    return VehicleModel(
      id: id ?? this.id,
      name: name ?? this.name,
      brand: brand ?? this.brand,
      model: model ?? this.model,
      currentMileage: currentMileage ?? this.currentMileage,
      type: type ?? this.type,
      insuranceExpiryDate: clearInsuranceExpiryDate
          ? null
          : insuranceExpiryDate ?? this.insuranceExpiryDate,
      photoBytes: clearPhoto ? null : photoBytes ?? this.photoBytes,
    );
  }
}
