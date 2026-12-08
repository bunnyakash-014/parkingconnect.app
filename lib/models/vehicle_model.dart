import 'package:cloud_firestore/cloud_firestore.dart';

class VehicleModel {
  final String id;
  final String ownerId;
  final String make;
  final String model;
  final String color;
  final String plateNumber;
  final String vehicleType; // Car, Bike, Truck, etc.
  final DateTime createdAt;

  VehicleModel({
    required this.id,
    required this.ownerId,
    required this.make,
    required this.model,
    required this.color,
    required this.plateNumber,
    required this.vehicleType,
    required this.createdAt,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'ownerId': ownerId,
      'make': make,
      'model': model,
      'color': color,
      'plateNumber': plateNumber,
      'vehicleType': vehicleType,
      'createdAt': Timestamp.fromDate(createdAt),
    };
  }

  factory VehicleModel.fromMap(Map<String, dynamic> map) {
    return VehicleModel(
      id: map['id'] ?? '',
      ownerId: map['ownerId'] ?? '',
      make: map['make'] ?? '',
      model: map['model'] ?? '',
      color: map['color'] ?? '',
      plateNumber: map['plateNumber'] ?? '',
      vehicleType: map['vehicleType'] ?? 'Car',
      createdAt: (map['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
    );
  }
}
