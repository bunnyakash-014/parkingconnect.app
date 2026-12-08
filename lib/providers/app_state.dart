import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/user_model.dart';
import '../services/auth_service.dart';
import '../services/firestore_service.dart';
import '../services/notification_service.dart';

class AppState extends ChangeNotifier {
  final AuthService _authService = AuthService();
  final FirestoreService _firestoreService = FirestoreService();
  final NotificationService _notificationService = NotificationService();

  UserModel? _currentUser;
  bool _isDarkMode = false;
  bool _isLoading = false;

  UserModel? get currentUser => _currentUser;
  bool get isDarkMode => _isDarkMode;
  bool get isLoading => _isLoading;
  bool get isLoggedIn => _currentUser != null;

  AppState() {
    _loadThemePreference();
  }

  Future<void> _loadThemePreference() async {
    final prefs = await SharedPreferences.getInstance();
    _isDarkMode = prefs.getBool('dark_mode') ?? false;
    notifyListeners();
  }

  Future<void> toggleDarkMode(bool value) async {
    _isDarkMode = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('dark_mode', value);
    if (_currentUser != null) {
      await _firestoreService
          .updateProfile(_currentUser!.uid, {'darkModeEnabled': value});
    }
    notifyListeners();
  }

  Future<void> setUser(UserModel? user) async {
    _currentUser = user;
    if (user != null) {
      _isDarkMode = user.darkModeEnabled;
      await _notificationService.initialize(user.uid);
    }
    notifyListeners();
  }

  void setLoading(bool value) {
    _isLoading = value;
    notifyListeners();
  }

  Future<void> refreshUser() async {
    if (_currentUser == null) return;
    final user = await _authService.getUserProfile(_currentUser!.uid);
    _currentUser = user;
    notifyListeners();
  }

  Future<void> signOut() async {
    await _authService.signOut();
    _currentUser = null;
    notifyListeners();
  }
}
