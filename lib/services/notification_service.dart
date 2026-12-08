import 'package:firebase_messaging/firebase_messaging.dart';
import 'firestore_service.dart';

/// Registers the device for FCM push notifications and keeps the token
/// saved on the user's profile so Cloud Functions can notify the owner
/// when a visitor requests a call or sends a quick message.
/// When the app is in the background or closed, Android shows the
/// notification automatically.
class NotificationService {
  final FirebaseMessaging _messaging = FirebaseMessaging.instance;
  final FirestoreService _firestore = FirestoreService();

  Future<void> initialize(String uid) async {
    await _messaging.requestPermission(alert: true, badge: true, sound: true);

    final token = await _messaging.getToken();
    if (token != null) {
      await _firestore.updateFcmToken(uid, token);
    }
    _messaging.onTokenRefresh.listen((newToken) {
      _firestore.updateFcmToken(uid, newToken);
    });
  }
}
