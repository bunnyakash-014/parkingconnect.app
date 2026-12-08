import 'package:cloud_firestore/cloud_firestore.dart';

/// Represents a registered ParkConnect user (vehicle owner).
class UserModel {
  final String uid;
  final String name;
  final String email;
  final String phone; // Stored securely, never exposed directly to visitors
  final String? photoUrl;
  final String qrId; // Permanent unique ID embedded in the user's QR code
  final DateTime createdAt;
  final bool darkModeEnabled;
  final String fcmToken;

  UserModel({
    required this.uid,
    required this.name,
    required this.email,
    required this.phone,
    this.photoUrl,
    required this.qrId,
    required this.createdAt,
    this.darkModeEnabled = false,
    this.fcmToken = '',
  });

  Map<String, dynamic> toMap() {
    return {
      'uid': uid,
      'name': name,
      'email': email,
      'phone': phone,
      'photoUrl': photoUrl,
      'qrId': qrId,
      'createdAt': Timestamp.fromDate(createdAt),
      'darkModeEnabled': darkModeEnabled,
      'fcmToken': fcmToken,
    };
  }

  factory UserModel.fromMap(Map<String, dynamic> map) {
    return UserModel(
      uid: map['uid'] ?? '',
      name: map['name'] ?? '',
      email: map['email'] ?? '',
      phone: map['phone'] ?? '',
      photoUrl: map['photoUrl'],
      qrId: map['qrId'] ?? '',
      createdAt: (map['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      darkModeEnabled: map['darkModeEnabled'] ?? false,
      fcmToken: map['fcmToken'] ?? '',
    );
  }

  UserModel copyWith({
    String? name,
    String? email,
    String? phone,
    String? photoUrl,
    bool? darkModeEnabled,
    String? fcmToken,
  }) {
    return UserModel(
      uid: uid,
      name: name ?? this.name,
      email: email ?? this.email,
      phone: phone ?? this.phone,
      photoUrl: photoUrl ?? this.photoUrl,
      qrId: qrId,
      createdAt: createdAt,
      darkModeEnabled: darkModeEnabled ?? this.darkModeEnabled,
      fcmToken: fcmToken ?? this.fcmToken,
    );
  }
}
