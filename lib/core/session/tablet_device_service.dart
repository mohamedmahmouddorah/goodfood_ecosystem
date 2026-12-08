import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import '../firebase/firebase_environment.dart';

class TabletDeviceAssignment {
  const TabletDeviceAssignment({required this.tabletId, required this.tableNo});

  final String tabletId;
  final int tableNo;
}

/// Persists the installation identity locally and its restaurant table in
/// Firestore so the same tablet can be recognized on every customer session.
class TabletDeviceService {
  TabletDeviceService._();

  static final instance = TabletDeviceService._();

  static const collectionName = 'tablet_devices';
  static const maxTableNumber = 10;
  static const _tabletIdKey = 'tablet_device_id_v1';
  static const _tableNoKey = 'tablet_table_no_v1';
  static const _uuid = Uuid();

  Future<String>? _tabletIdFuture;

  FirebaseFirestore get _store => FirebaseEnvironment.store;

  Future<String> tabletId() => _tabletIdFuture ??= _loadOrCreateTabletId();

  Future<String> _loadOrCreateTabletId() async {
    final preferences = await SharedPreferences.getInstance();
    final existing = preferences.getString(_tabletIdKey)?.trim();
    if (existing != null && existing.isNotEmpty) return existing;

    final id = _uuid.v4();
    await preferences.setString(_tabletIdKey, id);
    return id;
  }

  Future<TabletDeviceAssignment?> currentAssignment() async {
    final id = await tabletId();
    final preferences = await SharedPreferences.getInstance();
    try {
      final snapshot = await _store
          .collection(collectionName)
          .doc(id)
          .get(const GetOptions(source: Source.server));
      if (!snapshot.exists) {
        await preferences.remove(_tableNoKey);
        return null;
      }

      final tableNo = _validTableNo(snapshot.data()?['tableNo']);
      if (tableNo == null) {
        await preferences.remove(_tableNoKey);
        return null;
      }
      await preferences.setInt(_tableNoKey, tableNo);
      return TabletDeviceAssignment(tabletId: id, tableNo: tableNo);
    } catch (_) {
      // Keep a previously confirmed assignment available during an outage.
      final cachedTableNo = _validTableNo(preferences.getInt(_tableNoKey));
      if (cachedTableNo == null) rethrow;
      return TabletDeviceAssignment(tabletId: id, tableNo: cachedTableNo);
    }
  }

  Future<int?> currentTableNo() async =>
      (await currentAssignment())?.tableNo;

  /// First setup is create-only. An existing tablet can only be reassigned by
  /// an administrator through [reassignDevice].
  Future<void> assignCurrentDevice(int tableNo) async {
    _requireValidTableNo(tableNo);
    final id = await tabletId();
    final reference = _store.collection(collectionName).doc(id);
    final now = FieldValue.serverTimestamp();

    await _store.runTransaction((transaction) async {
      final existing = await transaction.get(reference);
      if (existing.exists) {
        throw StateError('This tablet already has a table assignment.');
      }
      transaction.set(reference, {
        'tabletId': id,
        'tableNo': tableNo,
        'createdAt': now,
        'updatedAt': now,
      });
    });

    final preferences = await SharedPreferences.getInstance();
    await preferences.setInt(_tableNoKey, tableNo);
  }

  Future<void> reassignDevice({
    required String tabletId,
    required int tableNo,
  }) async {
    _requireValidTableNo(tableNo);
    final actorUid = FirebaseEnvironment.auth.currentUser?.uid;
    if (actorUid == null) {
      throw StateError('An administrator must be signed in to reassign a tablet.');
    }

    await _store.collection(collectionName).doc(tabletId).update({
      'tableNo': tableNo,
      'updatedAt': FieldValue.serverTimestamp(),
      'updatedBy': actorUid,
    });

    if (tabletId == await this.tabletId()) {
      final preferences = await SharedPreferences.getInstance();
      await preferences.setInt(_tableNoKey, tableNo);
    }
  }

  static int? _validTableNo(Object? value) {
    if (value is! int) return null;
    if (value < 1 || value > maxTableNumber) {
      return null;
    }
    return value;
  }

  static void _requireValidTableNo(int tableNo) {
    if (tableNo < 1 || tableNo > maxTableNumber) {
      throw ArgumentError.value(
        tableNo,
        'tableNo',
        'Choose a table from 1 to $maxTableNumber.',
      );
    }
  }
}
