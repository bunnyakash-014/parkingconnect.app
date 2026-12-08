import 'package:hive_flutter/hive_flutter.dart';

/// Small local key-value cache (Hive). Firestore's own offline
/// persistence (enabled by default on Android) keeps vehicles, history
/// and the active session readable without a connection; this cache is
/// for extra values the app wants available instantly on launch.
class OfflineCacheService {
  static const String _boxName = 'parkconnect_cache';
  late Box _box;

  Future<void> init() async {
    await Hive.initFlutter();
    _box = await Hive.openBox(_boxName);
  }

  Future<void> cache(String key, dynamic value) => _box.put(key, value);
  T? read<T>(String key) => _box.get(key) as T?;
  Future<void> clear() => _box.clear();
}
