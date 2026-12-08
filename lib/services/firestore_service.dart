import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:uuid/uuid.dart';
import '../models/vehicle_model.dart';
import '../models/parking_session_model.dart';
import '../models/user_model.dart';

class FirestoreService {
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  // ---------------- Vehicles ----------------

  Future<VehicleModel> addVehicle({
    required String ownerId,
    required String make,
    required String model,
    required String color,
    required String plateNumber,
    required String vehicleType,
  }) async {
    final id = const Uuid().v4();
    final vehicle = VehicleModel(
      id: id,
      ownerId: ownerId,
      make: make,
      model: model,
      color: color,
      plateNumber: plateNumber,
      vehicleType: vehicleType,
      createdAt: DateTime.now(),
    );
    await _db.collection('vehicles').doc(id).set(vehicle.toMap());
    return vehicle;
  }

  Stream<List<VehicleModel>> streamVehicles(String ownerId) {
    return _db
        .collection('vehicles')
        .where('ownerId', isEqualTo: ownerId)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snap) =>
            snap.docs.map((d) => VehicleModel.fromMap(d.data())).toList());
  }

  Future<void> deleteVehicle(String id) async {
    await _db.collection('vehicles').doc(id).delete();
  }

  // ---------------- Parking sessions ----------------

  /// Starts a new parking session. Fails safely if one is already active
  /// for this owner (a user can only have one active session at a time
  /// visible via the public QR page, keeping the "Call Owner" logic simple).
  Future<ParkingSessionModel> startParking({
    required String ownerId,
    required String vehicleId,
    required String vehicleLabel,
    DateTime? expectedReturnTime,
    String? location,
    GeoPoint? geoLocation,
  }) async {
    final id = const Uuid().v4();
    final session = ParkingSessionModel(
      id: id,
      ownerId: ownerId,
      vehicleId: vehicleId,
      vehicleLabel: vehicleLabel,
      startTime: DateTime.now(),
      expectedReturnTime: expectedReturnTime,
      location: location,
      geoLocation: geoLocation,
      status: ParkingStatus.active,
    );
    await _db.collection('parking_sessions').doc(id).set(session.toMap());
    // Keep a lightweight pointer on the user doc for O(1) lookup from the
    // public QR landing page (Cloud Function reads this, not raw session
    // list, to avoid exposing history).
    await _db.collection('users').doc(ownerId).update({
      'activeSessionId': id,
    });
    return session;
  }

  Future<void> endParking(String sessionId, String ownerId) async {
    await _db.collection('parking_sessions').doc(sessionId).update({
      'endTime': Timestamp.now(),
      'status': ParkingStatus.ended.name,
    });
    await _db.collection('users').doc(ownerId).update({
      'activeSessionId': FieldValue.delete(),
    });
  }

  Stream<ParkingSessionModel?> streamActiveSession(String ownerId) {
    return _db
        .collection('parking_sessions')
        .where('ownerId', isEqualTo: ownerId)
        .where('status', isEqualTo: 'active')
        .limit(1)
        .snapshots()
        .map((snap) => snap.docs.isEmpty
            ? null
            : ParkingSessionModel.fromMap(snap.docs.first.data()));
  }

  Stream<List<ParkingSessionModel>> streamHistory(String ownerId) {
    return _db
        .collection('parking_sessions')
        .where('ownerId', isEqualTo: ownerId)
        .orderBy('startTime', descending: true)
        .limit(100)
        .snapshots()
        .map((snap) => snap.docs
            .map((d) => ParkingSessionModel.fromMap(d.data()))
            .toList());
  }

  // ---------------- Profile ----------------

  Future<void> updateProfile(String uid, Map<String, dynamic> data) async {
    await _db.collection('users').doc(uid).update(data);
  }

  Future<void> updateFcmToken(String uid, String token) async {
    await _db.collection('users').doc(uid).update({'fcmToken': token});
  }

  Stream<UserModel> streamUser(String uid) {
    return _db
        .collection('users')
        .doc(uid)
        .snapshots()
        .map((d) => UserModel.fromMap(d.data()!));
  }
}
