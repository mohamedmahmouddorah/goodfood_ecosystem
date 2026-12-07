import 'dart:async';
import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';
import 'chef_chat_cubit.dart';
import 'chef_order_assistant.dart';

/// One local food conversation. The owner marker binds it to the existing
/// customer identity without storing order records or granting order access.
class ChefSessionCache {
  ChefSessionCache(this._preferences, this._owner, {DateTime Function()? now})
    : now = now ?? DateTime.now,
      _raw = _preferences.getString(_key);

  static const duration = Duration(minutes: 5);
  static const _key = 'fagla.foodConversation.v1';
  final SharedPreferences _preferences;
  final String Function() _owner;
  final DateTime Function() now;
  Future<void> _writes = Future.value();
  String? _raw;
  Timer? _idleExpiry;
  List<ChefChatTurn>? routeTurns;
  Map<ChefOrderQuery, String> routePins = {};
  String? viewedOrder;
  bool orderContext = false;

  String get owner => _owner();

  Map<String, dynamic>? read(DateTime now) {
    _idleExpiry?.cancel();
    try {
      final raw = _raw;
      if (raw == null) return null;
      final value = jsonDecode(raw) as Map<String, dynamic>;
      final start = DateTime.fromMicrosecondsSinceEpoch(value['start'] as int);
      if (value['owner'] == owner &&
          !now.isBefore(start) &&
          now.isBefore(start.add(duration))) {
        return value;
      }
    } catch (_) {
      // A corrupt local cache is equivalent to a fresh conversation.
    }
    clear();
    return null;
  }

  void save(String owner, Map<String, Object?> data) {
    if (owner != this.owner) return;
    final encoded = jsonEncode({...data, 'owner': owner});
    _raw = encoded;
    _queue(() => _preferences.setString(_key, encoded));
  }

  void clear() {
    _idleExpiry?.cancel();
    _raw = null;
    routeTurns = null;
    routePins = {};
    viewedOrder = null;
    orderContext = false;
    _queue(() => _preferences.remove(_key));
  }

  void expireWhileClosed(DateTime start, DateTime Function() now) {
    _idleExpiry?.cancel();
    _idleExpiry = Timer(start.add(duration).difference(now()), () {
      if (read(now()) != null) expireWhileClosed(start, now);
    });
  }

  void _queue(Future<bool> Function() write) {
    _writes = _writes
        .then((_) => write())
        .then<void>((_) {}, onError: (Object _, StackTrace _) {});
  }

  Future<void> flush() => _writes;
}
