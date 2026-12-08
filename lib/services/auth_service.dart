import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:uuid/uuid.dart';
import '../models/user_model.dart';

/// Handles all authentication and initial user-document creation.
class AuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  User? get currentUser => _auth.currentUser;
  Stream<User?> get authStateChanges => _auth.authStateChanges();

  /// Registers a new user with email/password, creates their Firestore
  /// profile document, and generates their permanent QR ID.
  Future<UserModel> registerWithEmail({
    required String name,
    required String email,
    required String password,
    required String phone,
  }) async {
    final credential = await _auth.createUserWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );

    final uid = credential.user!.uid;
    // qrId is a permanent, unguessable identifier. It is the ONLY thing
    // ever encoded in the printed QR code -- no personal data is embedded.
    final qrId = const Uuid().v4();

    final user = UserModel(
      uid: uid,
      name: name.trim(),
      email: email.trim(),
      phone: phone.trim(),
      qrId: qrId,
      createdAt: DateTime.now(),
    );

    await _db.collection('users').doc(uid).set(user.toMap());
    // Reverse-lookup document so a scanned QR ID can resolve to the owner
    // uid without exposing any other field publicly.
    await _db.collection('qr_lookup').doc(qrId).set({
      'ownerId': uid,
      'createdAt': Timestamp.now(),
    });

    await credential.user!.updateDisplayName(name.trim());
    return user;
  }

  Future<UserModel?> loginWithEmail({
    required String email,
    required String password,
  }) async {
    final credential = await _auth.signInWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
    final doc =
        await _db.collection('users').doc(credential.user!.uid).get();
    if (!doc.exists) return null;
    return UserModel.fromMap(doc.data()!);
  }

  Future<void> sendPasswordReset(String email) async {
    await _auth.sendPasswordResetEmail(email: email.trim());
  }

  Future<void> signOut() async {
    await _auth.signOut();
  }

  Future<UserModel?> getUserProfile(String uid) async {
    final doc = await _db.collection('users').doc(uid).get();
    if (!doc.exists) return null;
    return UserModel.fromMap(doc.data()!);
  }
}
