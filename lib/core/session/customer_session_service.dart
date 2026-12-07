import 'dart:math';
import 'package:shared_preferences/shared_preferences.dart';

/// A fresh identity for each customer using the shared table tablet.
class CustomerSessionService {
  CustomerSessionService._();
  static const _activeSessionKey = 'active_customer_session_v1';

  static Future<String> startNewSession() async {
    final preferences = await SharedPreferences.getInstance();
    final random = Random.secure();
    final id = List<int>.generate(16, (_) => random.nextInt(256))
        .map((value) => value.toRadixString(16).padLeft(2, '0'))
        .join();
    await preferences.setString(_activeSessionKey, id);
    return id;
  }

  static Future<void> endCurrentSession() async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.remove(_activeSessionKey);
  }

  static Future<String?> existingSessionId() async {
    final preferences = await SharedPreferences.getInstance();
    final existing = preferences.getString(_activeSessionKey);
    if (existing == null || existing.isEmpty) return null;
    return existing;
  }

  static Future<String> currentSessionId() async {
    final existing = await existingSessionId();
    if (existing != null) return existing;
    return startNewSession();
  }
}
