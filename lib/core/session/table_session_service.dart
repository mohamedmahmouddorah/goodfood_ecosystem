import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../firebase/firebase_environment.dart';
import 'customer_session_service.dart';
import 'tablet_device_service.dart';

enum TableSessionStatus { none, active, idle, ended }

class NoAvailableTableException implements Exception {
  const NoAvailableTableException(this.maxTables);

  final int maxTables;

  @override
  String toString() => 'No tables are available (1-$maxTables).';
}

/// Immutable snapshot of the customer's table session, as last confirmed by
/// Firestore. UI must read this instead of caching session state locally.
class TableSessionInfo {
  const TableSessionInfo({
    this.status = TableSessionStatus.none,
    this.sessionId,
    this.tableNo,
    this.startedAt,
    this.lastActivityAt,
    this.endedAt,
    this.endReason,
    this.customerName,
    this.guests,
  });

  final TableSessionStatus status;
  final String? sessionId;
  final int? tableNo;
  final DateTime? startedAt;
  final DateTime? lastActivityAt;
  final DateTime? endedAt;
  final String? endReason;
  final String? customerName;
  final int? guests;

  bool get isActive =>
      status == TableSessionStatus.active || status == TableSessionStatus.idle;
  bool get isIdle => status == TableSessionStatus.idle;

  static const _keep = Object();

  TableSessionInfo copyWith({
    TableSessionStatus? status,
    int? tableNo,
    DateTime? startedAt,
    DateTime? lastActivityAt,
    DateTime? endedAt,
    String? endReason,
    Object? customerName = _keep,
    int? guests,
  }) {
    return TableSessionInfo(
      status: status ?? this.status,
      sessionId: sessionId,
      tableNo: tableNo ?? this.tableNo,
      startedAt: startedAt ?? this.startedAt,
      lastActivityAt: lastActivityAt ?? this.lastActivityAt,
      endedAt: endedAt ?? this.endedAt,
      endReason: endReason ?? this.endReason,
      customerName: identical(customerName, _keep)
          ? this.customerName
          : customerName as String?,
      guests: guests ?? this.guests,
    );
  }
}

/// One active customer session per table tablet.
/// Firestore is the source of truth so an admin can end a session remotely.
class TableSessionService {
  TableSessionService._();

  static final TableSessionService instance = TableSessionService._();

  // Production inactivity policy: warn before closing an empty session;
  // after a delivered order, keep the dining session idle for 30 minutes.
  static const idleDuration = Duration(minutes: 5);
  static const postDeliveryGrace = Duration(minutes: 30);
  static const activeOrderRecheck = Duration(seconds: 5);
  static const autoAssignmentTableCount =
      TabletDeviceService.maxTableNumber;

  FirebaseFirestore get _store => FirebaseEnvironment.store;
  FirebaseAuth get _auth => FirebaseEnvironment.auth;

  String? _sessionDocumentId;
  String? _sessionId;
  int? _tableNo;
  Timer? _idleTimer;
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _sessionSub;
  GlobalKey<NavigatorState>? _navigatorKey;
  bool _ending = false;
  DateTime? _lastActivityWriteAt;
  Timer? _listenerRetryTimer;
  Timer? _heartbeatTimer;
  static const heartbeatInterval = Duration(seconds: 15);
  int _listenerRetries = 0;

  /// Live session state. Updated synchronously the moment Firestore reports a
  /// change (including an admin ending the session), so widgets can bind to it
  /// with a ValueListenableBuilder and never show a stale "Active".
  final ValueNotifier<TableSessionInfo> sessionInfo =
      ValueNotifier<TableSessionInfo>(const TableSessionInfo());

  String? get activeSessionId => _sessionId;
  int? get activeTableNo => _tableNo;
  bool get hasActiveSession => _sessionDocumentId != null;

  void configure(GlobalKey<NavigatorState> navigatorKey) {
    _navigatorKey = navigatorKey;
  }

  /// Starts a Firestore session, choosing the first free demo table when none
  /// has been assigned to this tablet yet.
  Future<int> startSession({
    int? tableNo,
    required String sessionId,
    int? guests,
    String? customerName,
  }) async {
    if ((tableNo != null && tableNo <= 0) || sessionId.trim().isEmpty) {
      throw ArgumentError(
        'A valid session ID and optional table number are required.',
      );
    }

    await _stopLocalTimers();
    _listenerRetryTimer?.cancel();
    await _sessionSub?.cancel();
    _sessionSub = null;

    final previousId = _sessionDocumentId;
    if (previousId != null) {
      try {
        await _store.collection('table_sessions').doc(previousId).update({
          'status': 'ended',
          'endedAt': FieldValue.serverTimestamp(),
          'endReason': 'replaced',
        });
      } catch (_) {}
    }
    _sessionDocumentId = null;
    _sessionId = null;
    _tableNo = null;

    // Never resurrect a session that was already closed (for example by an
    // admin) just because this device still remembers its ID locally.
    var effectiveId = sessionId;
    try {
      final own = await _store
          .collection('table_sessions')
          .doc(sessionId)
          .get();
      if (own.exists && !['active', 'idle'].contains(own.data()?['status'])) {
        effectiveId = await CustomerSessionService.startNewSession();
      }
    } catch (_) {}

    final ref = _store.collection('table_sessions').doc(effectiveId);
    final sessionData = {
      'sessionId': effectiveId,
      'status': 'active',
      'startedAt': FieldValue.serverTimestamp(),
      'lastActivityAt': FieldValue.serverTimestamp(),
      'endedAt': null,
      'endReason': null,
      'tabletId': await TabletDeviceService.instance.tabletId(),
    };

    final configuredTableNo =
        tableNo ?? await TabletDeviceService.instance.currentTableNo();
    final assignedTableNo = configuredTableNo == null
        ? await _startSessionAtFirstAvailableTable(
            ref,
            sessionData,
            effectiveId,
          )
        : await _startSessionAtAssignedTable(
            ref,
            sessionData,
            effectiveId,
            configuredTableNo,
          );

    _sessionDocumentId = ref.id;
    _sessionId = effectiveId;
    _tableNo = assignedTableNo;
    _ending = false;
    _lastActivityWriteAt = null;
    _listenerRetries = 0;

    final now = DateTime.now();
    sessionInfo.value = TableSessionInfo(
      status: TableSessionStatus.active,
      sessionId: effectiveId,
      tableNo: assignedTableNo,
      startedAt: now,
      lastActivityAt: now,
      customerName: customerName,
      guests: guests,
    );

    _listen(ref);
    _resetIdleTimer();
    _startHeartbeat();
    return assignedTableNo;
  }

  Future<int> _startSessionAtAssignedTable(
    DocumentReference<Map<String, dynamic>> ref,
    Map<String, Object?> sessionData,
    String effectiveId,
    int tableNo,
  ) async {
    final existing = await _store
        .collection('table_sessions')
        .where('tableNo', isEqualTo: tableNo)
        .get();

    for (final document in existing.docs) {
      if (document.id != effectiveId &&
          ['active', 'idle'].contains(document.data()['status'])) {
        await document.reference.update({
          'status': 'ended',
          'endedAt': FieldValue.serverTimestamp(),
          'endReason': 'replaced',
        });
      }
    }

    await ref.set({...sessionData, 'tableNo': tableNo});
    return tableNo;
  }

  Future<int> _startSessionAtFirstAvailableTable(
    DocumentReference<Map<String, dynamic>> ref,
    Map<String, Object?> sessionData,
    String effectiveId,
  ) async {
    await TabletDeviceService.instance.ensureDefaultTables();
    final configuredTables = await TabletDeviceService.instance.getTableNumbers();
    if (configuredTables.isEmpty) throw const NoAvailableTableException(0);
    final activeSessions = await _store
        .collection('table_sessions')
        .where('status', whereIn: const ['active', 'idle'])
        .get(const GetOptions(source: Source.server));
    final sessionReferences =
        <String, DocumentReference<Map<String, dynamic>>>{};
    for (final document in activeSessions.docs) {
      if (document.id == effectiveId) continue;
      final tableNo = (document.data()['tableNo'] as num?)?.toInt();
      if (tableNo != null &&
          tableNo >= 1 &&
          configuredTables.contains(tableNo)) {
        sessionReferences[document.id] = document.reference;
      }
    }

    // Lock documents serialize competing assignments. Session status remains
    // the source of truth, so stale locks do not keep ended sessions occupied.
    final lockReferences = configuredTables
        .map((number) => _store.collection('table_sessions')
            .doc('_auto_table_lock_$number'))
        .toList();

    return _store.runTransaction<int>((transaction) async {
      final lockSnapshots = <DocumentSnapshot<Map<String, dynamic>>>[];
      for (final lockReference in lockReferences) {
        lockSnapshots.add(await transaction.get(lockReference));
      }

      for (final lockSnapshot in lockSnapshots) {
        final lockSessionId = lockSnapshot.data()?['sessionId'];
        if (lockSessionId is String &&
            lockSessionId.isNotEmpty &&
            lockSessionId != effectiveId) {
          sessionReferences.putIfAbsent(
            lockSessionId,
            () => _store.collection('table_sessions').doc(lockSessionId),
          );
        }
      }

      final sessionSnapshots =
          <String, DocumentSnapshot<Map<String, dynamic>>>{};
      for (final entry in sessionReferences.entries) {
        sessionSnapshots[entry.key] = await transaction.get(entry.value);
      }

      final occupiedTables = <int>{};
      for (final snapshot in sessionSnapshots.values) {
        final data = snapshot.data();
        if (data == null || !['active', 'idle'].contains(data['status'])) {
          continue;
        }
        final tableNo = (data['tableNo'] as num?)?.toInt();
        if (tableNo != null &&
            tableNo >= 1 &&
            configuredTables.contains(tableNo)) {
          occupiedTables.add(tableNo);
        }
      }

      final tableNo = configuredTables.firstWhere(
        (number) => !occupiedTables.contains(number),
        orElse: () => throw NoAvailableTableException(configuredTables.length),
      );
      transaction.set(lockReferences[configuredTables.indexOf(tableNo)], {
        'status': 'allocation_lock',
        'sessionId': effectiveId,
        'tableNo': tableNo,
      });
      transaction.set(ref, {...sessionData, 'tableNo': tableNo});
      return tableNo;
    });
  }

  static int firstAvailableTableNo(
    Iterable<int> occupiedTables, {
    int maxTables = autoAssignmentTableCount,
  }) {
    if (maxTables < 1) {
      throw ArgumentError.value(maxTables, 'maxTables', 'Must be positive.');
    }

    final occupied = occupiedTables.toSet();
    for (var tableNo = 1; tableNo <= maxTables; tableNo++) {
      if (!occupied.contains(tableNo)) return tableNo;
    }
    throw NoAvailableTableException(maxTables);
  }

  /// Keeps the live session info in sync after the customer edits their
  /// details (table / guests / name) without starting a new session.
  Future<void> updateCustomerDetails({
    required int tableNo,
    required int guests,
    String? customerName,
  }) async {
    final id = _sessionDocumentId;
    if (id == null || _ending) return;
    final tableChanged = _tableNo != tableNo;
    _tableNo = tableNo;
    sessionInfo.value = sessionInfo.value.copyWith(
      tableNo: tableNo,
      guests: guests,
      customerName: customerName,
    );
    if (!tableChanged) return;
    try {
      await _store.collection('table_sessions').doc(id).update({
        'tableNo': tableNo,
      });
    } catch (_) {
      // Best effort: the session itself stays valid.
    }
  }

  // ---------------------------------------------------------------------------
  // Real-time synchronisation with the admin
  // ---------------------------------------------------------------------------

  void _listen(DocumentReference<Map<String, dynamic>> ref) {
    _sessionSub?.cancel();
    _sessionSub = ref.snapshots().listen(
      (snapshot) {
        _listenerRetries = 0;
        _applySnapshot(snapshot);
      },
      onError: (_) => _scheduleListenerRetry(ref),
    );
  }

  /// A dead listener would leave this tablet showing a stale "Active", so
  /// re-subscribe with a short back-off and re-check the server meanwhile.
  void _scheduleListenerRetry(DocumentReference<Map<String, dynamic>> ref) {
    if (_ending || _sessionDocumentId != ref.id) return;
    _listenerRetryTimer?.cancel();
    final seconds = 2 << (_listenerRetries > 3 ? 3 : _listenerRetries);
    _listenerRetries++;
    _listenerRetryTimer = Timer(Duration(seconds: seconds), () {
      if (_ending || _sessionDocumentId != ref.id) return;
      _listen(ref);
      unawaited(verifyWithServer());
    });
  }

  void _applySnapshot(DocumentSnapshot<Map<String, dynamic>> snapshot) {
    if (_ending || _sessionDocumentId != snapshot.id) return;
    final data = snapshot.data();
    if (data == null) {
      // A missing document is only conclusive when it comes from the server.
      if (!snapshot.metadata.isFromCache) {
        unawaited(_finishFromRemote(reason: 'session_deleted'));
      }
      return;
    }
    final remoteStatus = data['status']?.toString();
    if (remoteStatus != 'active' && remoteStatus != 'idle') {
      unawaited(_finishFromRemote(reason: data['endReason'] as String?));
      return;
    }
    final tableNo = (data['tableNo'] as num?)?.toInt();
    if (tableNo != null) _tableNo = tableNo;
    final current = sessionInfo.value;
    sessionInfo.value = current.copyWith(
      status: remoteStatus == 'idle'
          ? TableSessionStatus.idle
          : TableSessionStatus.active,
      tableNo: tableNo,
      startedAt: _toDate(data['startedAt']),
      lastActivityAt: _toDate(data['lastActivityAt']),
    );
  }

  DateTime? _toDate(dynamic value) =>
      value is Timestamp ? value.toDate() : null;

  /// Reads the session straight from the server and applies it. Called when
  /// the app returns to the foreground so nothing stale survives a missed event.
  Future<void> verifyWithServer() async {
    final id = _sessionDocumentId;
    if (id == null || _ending) return;
    try {
      final snapshot = await _store
          .collection('table_sessions')
          .doc(id)
          .get(const GetOptions(source: Source.server));
      if (snapshot.exists) {
        _applySnapshot(snapshot);
      } else {
        unawaited(_finishFromRemote(reason: 'session_deleted'));
      }
    } catch (_) {
      // Offline: the listener (or its retry) will catch up.
    }
  }

  void _markEnded(String? reason) {
    sessionInfo.value = sessionInfo.value.copyWith(
      status: TableSessionStatus.ended,
      endedAt: DateTime.now(),
      endReason: reason,
    );
  }

  /// Called by the app-level activity listener while a customer session is active.
  void registerActivity() {
    if (!hasActiveSession || _ending) return;
    _resetIdleTimer();
    if (sessionInfo.value.isIdle) {
      sessionInfo.value = sessionInfo.value.copyWith(
        status: TableSessionStatus.active,
        lastActivityAt: DateTime.now(),
      );
      final id = _sessionDocumentId;
      if (id != null) {
        unawaited(_store.collection('table_sessions').doc(id).update({
          'status': 'active',
          'lastActivityAt': FieldValue.serverTimestamp(),
        }));
      }
    }
    _writeLastActivity();
  }

  Future<void> _writeLastActivity() async {
    final id = _sessionDocumentId;
    final now = DateTime.now();
    if (id == null ||
        (_lastActivityWriteAt != null &&
            now.difference(_lastActivityWriteAt!) <
                const Duration(seconds: 10))) {
      return;
    }

    _lastActivityWriteAt = now;
    try {
      await _store.collection('table_sessions').doc(id).update({
        'lastActivityAt': FieldValue.serverTimestamp(),
      });
    } catch (_) {
      // Activity tracking is best-effort; local timeout must keep working.
    }
  }

  void _resetIdleTimer() {
    _idleTimer?.cancel();
    _idleTimer = Timer(idleDuration, _showIdleWarning);
  }

  Future<void> _showIdleWarning() async {
    if (!hasActiveSession || _ending) return;

    final sessionId = _sessionId;
    if (sessionId == null) return;

    try {
      final orders = await _store
          .collection('orders')
          .where('sessionId', isEqualTo: sessionId)
          .get(const GetOptions(source: Source.server));
      if (!hasActiveSession || _ending || _sessionId != sessionId) return;

      var hasActiveOrder = false;
      var hasDeliveredOrder = false;
      var hasUnknownStatus = false;
      DateTime? latestDeliveredAt;

      for (final document in orders.docs) {
        final data = document.data();
        final status = data['status']?.toString().toLowerCase();
        if (status == 'pending' || status == 'preparing' || status == 'ready') {
          hasActiveOrder = true;
        } else if (status == 'delivered') {
          hasDeliveredOrder = true;
          final value = data['deliveredAt'];
          final deliveredAt = value is Timestamp ? value.toDate() : null;
          if (deliveredAt != null &&
              (latestDeliveredAt == null || deliveredAt.isAfter(latestDeliveredAt))) {
            latestDeliveredAt = deliveredAt;
          }
        } else if (status != 'canceled') {
          hasUnknownStatus = true;
        }
      }

      if (hasActiveOrder || hasUnknownStatus) {
        _idleTimer?.cancel();
        _idleTimer = Timer(activeOrderRecheck, _showIdleWarning);
        return;
      }

      if (hasDeliveredOrder) {
        final lastActivity = sessionInfo.value.lastActivityAt;
        final idleSince = latestDeliveredAt == null
            ? lastActivity
            : (lastActivity != null && lastActivity.isAfter(latestDeliveredAt)
                ? lastActivity
                : latestDeliveredAt);
        final deliveredIdleFor = idleSince == null
            ? postDeliveryGrace
            : DateTime.now().difference(idleSince);
        final remaining = postDeliveryGrace - deliveredIdleFor;
        if (remaining > Duration.zero) {
          _idleTimer?.cancel();
          _idleTimer = Timer(remaining, _showIdleWarning);
          return;
        }
        // Delivered is the end of the order, not the dining session.
        // Keep the session open and mark it idle until the customer acts
        // again or the admin explicitly ends it.
        final id = _sessionDocumentId;
        if (id != null) {
          await _store.collection('table_sessions').doc(id).update({
            'status': 'idle',
            'idleAt': FieldValue.serverTimestamp(),
          });
        }
        if (!hasActiveSession || _ending) return;
        sessionInfo.value = sessionInfo.value.copyWith(
          status: TableSessionStatus.idle,
        );
        _idleTimer?.cancel();
        _idleTimer = null;
        return;
      }

      // No orders, or all orders were canceled: warn the customer first.
      // The customer can continue the session or end it immediately.
      final navigator = _navigatorKey?.currentState;
      final context = navigator?.overlay?.context;
      if (context == null || !context.mounted) {
        await endSession(reason: 'idle_timeout');
        return;
      }
      final keepOpen = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Are you still there?'),
          content: const Text(
            'There are no active orders. Your dining session is about to close. '
            'Would you like to continue?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('End session'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Continue session'),
            ),
          ],
        ),
      );
      if (!hasActiveSession || _ending) return;
      if (keepOpen == true) {
        registerActivity();
      } else {
        await endSession(reason: 'idle_timeout');
      }
    } catch (_) {
      // If order state cannot be verified, fail safe and keep the session open.
      _idleTimer?.cancel();
      _idleTimer = Timer(activeOrderRecheck, _showIdleWarning);
    }
  }

  /// Ends the customer session only. Existing orders remain untouched.
  Future<void> endSession({
    String reason = 'customer_timeout',
    bool returnToWelcome = true,
  }) async {
    if (_ending || !hasActiveSession) return;
    _ending = true;
    final id = _sessionDocumentId;
    _markEnded(reason);

    try {
      if (id != null) {
        await _store.collection('table_sessions').doc(id).update({
          'status': 'ended',
          'endedAt': FieldValue.serverTimestamp(),
          'endReason': reason,
        });
      }
    } catch (_) {
      // Clear this tablet locally even if Firestore rejects the update.
    }

    await _finishLocally(
      signOutCustomer: true,
      returnToWelcome: returnToWelcome,
    );
  }

  Future<void> _finishFromRemote({String? reason}) async {
    if (_ending || !hasActiveSession) return;
    _ending = true;
    // Flip the visible state first, before any awaited cleanup.
    _markEnded(reason ?? 'ended_by_admin');
    await _finishLocally(signOutCustomer: true, returnToWelcome: true);
  }

  Future<void> _finishLocally({
    required bool signOutCustomer,
    required bool returnToWelcome,
  }) async {
    try {
      final hadSession = hasActiveSession;

      await _stopLocalTimers();
      _listenerRetryTimer?.cancel();
      _listenerRetryTimer = null;
      await _sessionSub?.cancel();
      _sessionSub = null;
      _sessionDocumentId = null;
      _sessionId = null;
      _tableNo = null;
        _lastActivityWriteAt = null;

      await CustomerSessionService.endCurrentSession();

      if (signOutCustomer &&
          hadSession &&
          _auth.currentUser?.isAnonymous == true) {
        try {
          await _auth.signOut();
        } catch (_) {}
      }

      final navigator = _navigatorKey?.currentState;
      if (returnToWelcome && hadSession && navigator != null) {
        navigator.pushNamedAndRemoveUntil('/welcome', (route) => false);
      }
    } finally {
      _ending = false;
    }
  }

  /// Proves the tablet is still alive even when the customer is not touching
  /// the screen. If the browser/app dies without a chance to end the session,
  /// the heartbeat stops and the admin can detect the dead session quickly.
  void _startHeartbeat() {
    _heartbeatTimer?.cancel();
    _heartbeatTimer = Timer.periodic(heartbeatInterval, (_) async {
      final id = _sessionDocumentId;
      if (id == null || _ending) return;
      try {
        await _store.collection('table_sessions').doc(id).update({
          'lastHeartbeatAt': FieldValue.serverTimestamp(),
        });
      } catch (_) {}
    });
  }

  Future<void> _stopLocalTimers() async {
    _heartbeatTimer?.cancel();
    _heartbeatTimer = null;
    _idleTimer?.cancel();
    _idleTimer = null;
  }

  Future<void> dispose() async {
    await _stopLocalTimers();
    _listenerRetryTimer?.cancel();
    await _sessionSub?.cancel();
    _sessionSub = null;
  }
}
