import 'package:cloud_firestore/cloud_firestore.dart';

enum ParkingStatus { active, ended }

class ParkingSessionModel {
  final String id;
  final String ownerId;
  final String vehicleId;
  final String vehicleLabel; // e.g. "Red Honda Activa - KA01AB1234"
  final DateTime startTime;
  final DateTime? endTime;
  final DateTime? expectedReturnTime;
  final String? location; // Optional free-text or geopoint-derived label
  final GeoPoint? geoLocation;
  final ParkingStatus status;

  ParkingSessionModel({
    required this.id,
    required this.ownerId,
    required this.vehicleId,
    required this.vehicleLabel,
    required this.startTime,
    this.endTime,
    this.expectedReturnTime,
    this.location,
    this.geoLocation,
    required this.status,
  });

  Duration get elapsed => (endTime ?? DateTime.now()).difference(startTime);

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'ownerId': ownerId,
      'vehicleId': vehicleId,
      'vehicleLabel': vehicleLabel,
      'startTime': Timestamp.fromDate(startTime),
      'endTime': endTime != null ? Timestamp.fromDate(endTime!) : null,
      'expectedReturnTime': expectedReturnTime != null
          ? Timestamp.fromDate(expectedReturnTime!)
          : null,
      'location': location,
      'geoLocation': geoLocation,
      'status': status.name,
    };
  }

  factory ParkingSessionModel.fromMap(Map<String, dynamic> map) {
    return ParkingSessionModel(
      id: map['id'] ?? '',
      ownerId: map['ownerId'] ?? '',
      vehicleId: map['vehicleId'] ?? '',
      vehicleLabel: map['vehicleLabel'] ?? '',
      startTime: (map['startTime'] as Timestamp?)?.toDate() ?? DateTime.now(),
      endTime: (map['endTime'] as Timestamp?)?.toDate(),
      expectedReturnTime: (map['expectedReturnTime'] as Timestamp?)?.toDate(),
      location: map['location'],
      geoLocation: map['geoLocation'],
      status: (map['status'] == 'ended')
          ? ParkingStatus.ended
          : ParkingStatus.active,
    );
  }
}
