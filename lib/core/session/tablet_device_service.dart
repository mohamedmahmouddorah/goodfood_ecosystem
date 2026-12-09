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
  static const maxTableNumber = 10; // Legacy fallback for older installations.
  static const tablesCollectionName = 'restaurant_tables';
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


  /// Live, administrator-managed table numbers.
  Stream<List<int>> watchTableNumbers() {
    return _store.collection(tablesCollectionName).snapshots().map((snapshot) {
      final values = snapshot.docs
          .map((doc) => (doc.data()['tableNo'] as num?)?.toInt())
          .whereType<int>()
          .where((number) => number > 0)
          .toSet()
          .toList()
        ..sort();
      return values;
    });
  }

  Future<List<int>> getTableNumbers() async {
    final snapshot = await _store.collection(tablesCollectionName).get();
    final values = snapshot.docs
        .map((doc) => (doc.data()['tableNo'] as num?)?.toInt())
        .whereType<int>()
        .where((number) => number > 0)
        .toSet()
        .toList()
      ..sort();
    return values;
  }

  /// One-time migration for installations that used the old fixed 1..10 list.
  Future<void> ensureDefaultTables() async {
    final collection = _store.collection(tablesCollectionName);
    final existing = await collection.limit(1).get();
    if (existing.docs.isEmpty) {
      final batch = _store.batch();
      for (var number = 1; number <= maxTableNumber; number++) {
        batch.set(collection.doc(number.toString()), {
          'tableNo': number,
          'createdAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }
      await batch.commit();
    }
    // Backfill ownership for assignments created before table management existed.
    final assignments = await _store.collection(collectionName).get();
    final migration = _store.batch();
    for (final assignment in assignments.docs) {
      final number = (assignment.data()['tableNo'] as num?)?.toInt();
      if (number == null) continue;
      final tableRef = collection.doc(number.toString());
      migration.set(tableRef, {
        'tableNo': number,
        'assignedTabletId': assignment.id,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    }
    if (assignments.docs.isNotEmpty) await migration.commit();
  }

  Future<void> addTable(int tableNo) async {
    _requirePositiveTableNo(tableNo);
    final ref = _store.collection(tablesCollectionName).doc(tableNo.toString());
    await _store.runTransaction((transaction) async {
      final existing = await transaction.get(ref);
      if (existing.exists) throw StateError('Table $tableNo already exists.');
      transaction.set(ref, {
        'tableNo': tableNo,
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
  }

  Future<void> renameTable({
    required int oldTableNo,
    required int newTableNo,
  }) async {
    _requirePositiveTableNo(newTableNo);
    if (oldTableNo == newTableNo) return;
    final oldRef = _store.collection(tablesCollectionName).doc(oldTableNo.toString());
    final newRef = _store.collection(tablesCollectionName).doc(newTableNo.toString());
    final sessions = await _store.collection('table_sessions')
        .where('tableNo', isEqualTo: oldTableNo).get();
    await _store.runTransaction((transaction) async {
      final oldSnapshot = await transaction.get(oldRef);
      final newSnapshot = await transaction.get(newRef);
      if (!oldSnapshot.exists) throw StateError('Table $oldTableNo does not exist.');
      if (newSnapshot.exists) throw StateError('Table $newTableNo already exists.');
      final data = oldSnapshot.data() ?? <String, dynamic>{};
      final assignedTabletId = data['assignedTabletId'];
      transaction.set(newRef, {
        ...data,
        'tableNo': newTableNo,
        'updatedAt': FieldValue.serverTimestamp(),
      });
      transaction.delete(oldRef);
      if (assignedTabletId is String && assignedTabletId.isNotEmpty) {
        transaction.update(_store.collection(collectionName).doc(assignedTabletId), {
          'tableNo': newTableNo,
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }
    });
    final batch = _store.batch();
    for (final session in sessions.docs) {
      if (session.data()['status'] == 'active' || session.data()['status'] == 'idle') {
        batch.update(session.reference, {'tableNo': newTableNo});
      }
    }
    await batch.commit();
  }

  Future<void> deleteTable(int tableNo) async {
    final tableRef = _store.collection(tablesCollectionName).doc(tableNo.toString());
    final activeSessions = await _store.collection('table_sessions')
        .where('tableNo', isEqualTo: tableNo)
        .where('status', whereIn: const ['active', 'idle']).get();
    if (activeSessions.docs.isNotEmpty) {
      throw StateError('This table has an active customer session.');
    }
    await _store.runTransaction((transaction) async {
      final table = await transaction.get(tableRef);
      if (!table.exists) return;
      final assignedTabletId = table.data()?['assignedTabletId'];
      if (assignedTabletId is String && assignedTabletId.isNotEmpty) {
        throw StateError('Unassign the tablet before deleting this table.');
      }
      transaction.delete(tableRef);
    });
  }

  Future<void> unassignDevice(String tabletId) async {
    final reference = _store.collection(collectionName).doc(tabletId);
    await _store.runTransaction((transaction) async {
      final assignment = await transaction.get(reference);
      if (!assignment.exists) return;
      final tableNo = (assignment.data()?['tableNo'] as num?)?.toInt();
      if (tableNo != null) {
        final tableRef = _store.collection(tablesCollectionName).doc(tableNo.toString());
        final table = await transaction.get(tableRef);
        if (table.exists && table.data()?['assignedTabletId'] == tabletId) {
          transaction.update(tableRef, {
            'assignedTabletId': FieldValue.delete(),
            'updatedAt': FieldValue.serverTimestamp(),
          });
        }
      }
      transaction.delete(reference);
    });
    if (tabletId == await this.tabletId()) {
      final preferences = await SharedPreferences.getInstance();
      await preferences.remove(_tableNoKey);
    }
  }

  static void _requirePositiveTableNo(int tableNo) {
    if (tableNo < 1) {
      throw ArgumentError.value(tableNo, 'tableNo', 'Table number must be positive.');
    }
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
    _requirePositiveTableNo(tableNo);
    final id = await tabletId();
    final reference = _store.collection(collectionName).doc(id);
    final now = FieldValue.serverTimestamp();

    await _store.runTransaction((transaction) async {
      final existing = await transaction.get(reference);
      if (existing.exists) {
        throw StateError('This tablet already has a table assignment.');
      }
      final tableRef = _store.collection(tablesCollectionName).doc(tableNo.toString());
      final table = await transaction.get(tableRef);
      if (!table.exists) throw StateError('Table $tableNo is not configured.');
      final assignedTabletId = table.data()?['assignedTabletId'];
      if (assignedTabletId is String && assignedTabletId.isNotEmpty) {
        throw StateError('Table $tableNo is already assigned.');
      }
      transaction.update(tableRef, {
        'assignedTabletId': id,
        'updatedAt': FieldValue.serverTimestamp(),
      });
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
    _requirePositiveTableNo(tableNo);
    final actorUid = FirebaseEnvironment.auth.currentUser?.uid;
    if (actorUid == null) {
      throw StateError('An administrator must be signed in to reassign a tablet.');
    }
    final reference = _store.collection(collectionName).doc(tabletId);
    await _store.runTransaction((transaction) async {
      final current = await transaction.get(reference);
      if (!current.exists) throw StateError('Tablet assignment no longer exists.');
      final previousTableNo = (current.data()?['tableNo'] as num?)?.toInt();
      final tableRef = _store.collection(tablesCollectionName).doc(tableNo.toString());
      final table = await transaction.get(tableRef);
      if (!table.exists) throw StateError('Table $tableNo is not configured.');
      final assignedTabletId = table.data()?['assignedTabletId'];
      if (assignedTabletId is String && assignedTabletId.isNotEmpty && assignedTabletId != tabletId) {
        throw StateError('Table $tableNo is already assigned to another tablet.');
      }
      if (previousTableNo != null && previousTableNo != tableNo) {
        final previousRef = _store.collection(tablesCollectionName).doc(previousTableNo.toString());
        final previous = await transaction.get(previousRef);
        if (previous.exists && previous.data()?['assignedTabletId'] == tabletId) {
          transaction.update(previousRef, {'assignedTabletId': FieldValue.delete()});
        }
      }
      transaction.update(tableRef, {
        'assignedTabletId': tabletId,
        'updatedAt': FieldValue.serverTimestamp(),
      });
      transaction.update(reference, {
        'tableNo': tableNo,
        'updatedAt': FieldValue.serverTimestamp(),
        'updatedBy': actorUid,
      });
    });

    if (tabletId == await this.tabletId()) {
      final preferences = await SharedPreferences.getInstance();
      await preferences.setInt(_tableNoKey, tableNo);
    }
  }

  static int? _validTableNo(Object? value) {
    if (value is! int) return null;
    if (value < 1) {
      return null;
    }
    return value;
  }

  static void _requireValidTableNo(int tableNo) {
    if (tableNo < 1) {
      throw ArgumentError.value(
        tableNo,
        'tableNo',
        'Choose a valid positive table number.',
      );
    }
  }
}
