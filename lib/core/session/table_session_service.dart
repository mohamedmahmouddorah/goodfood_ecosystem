import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../firebase/firebase_environment.dart';
import 'customer_session_service.dart';

enum TableSessionStatus { none, active, ended }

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

  bool get isActive => status == TableSessionStatus.active;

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

  // Test setting: 30 seconds. Switch to Duration(minutes: 3) for production.
  static const idleDuration = Duration(seconds: 30);
  static const warningDuration = Duration(seconds: 30);

  FirebaseFirestore get _store => FirebaseEnvironment.store;
  FirebaseAuth get _auth => FirebaseEnvironment.auth;

  String? _sessionDocumentId;
  String? _sessionId;
  int? _tableNo;
  Timer? _idleTimer;
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _sessionSub;
  GlobalKey<NavigatorState>? _navigatorKey;
  bool _ending = false;
  bool _warningVisible = false;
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

  /// Starts the Firestore session using the same ID used by local order tracking.
  /// Called after the customer has entered the table number.
  Future<String> startSession({
    required int tableNo,
    required String sessionId,
    int? guests,
    String? customerName,
  }) async {
    if (tableNo <= 0 || sessionId.trim().isEmpty) {
      throw ArgumentError('A valid table number and session ID are required.');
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
      if (own.exists && own.data()?['status'] != 'active') {
        effectiveId = await CustomerSessionService.startNewSession();
      }
    } catch (_) {}

    // A table has one tablet, so close any stale active session for this table.
    final existing = await _store
        .collection('table_sessions')
        .where('tableNo', isEqualTo: tableNo)
        .get();

    for (final document in existing.docs) {
      if (document.id != effectiveId &&
          document.data()['status'] == 'active') {
        await document.reference.update({
          'status': 'ended',
          'endedAt': FieldValue.serverTimestamp(),
          'endReason': 'replaced',
        });
      }
    }

    final ref = _store.collection('table_sessions').doc(effectiveId);
    await ref.set({
      'sessionId': effectiveId,
      'tableNo': tableNo,
      'status': 'active',
      'startedAt': FieldValue.serverTimestamp(),
      'lastActivityAt': FieldValue.serverTimestamp(),
      'endedAt': null,
      'endReason': null,
    });

    _sessionDocumentId = ref.id;
    _sessionId = effectiveId;
    _tableNo = tableNo;
    _ending = false;
    _warningVisible = false;
    _lastActivityWriteAt = null;
    _listenerRetries = 0;

    final now = DateTime.now();
    sessionInfo.value = TableSessionInfo(
      status: TableSessionStatus.active,
      sessionId: effectiveId,
      tableNo: tableNo,
      startedAt: now,
      lastActivityAt: now,
      customerName: customerName,
      guests: guests,
    );

    _listen(ref);
    _resetIdleTimer();
    _startHeartbeat();
    return effectiveId;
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
    if (data['status'] != 'active') {
      unawaited(_finishFromRemote(reason: data['endReason'] as String?));
      return;
    }
    final tableNo = (data['tableNo'] as num?)?.toInt();
    if (tableNo != null) _tableNo = tableNo;
    final current = sessionInfo.value;
    sessionInfo.value = current.copyWith(
      status: TableSessionStatus.active,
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
    if (!hasActiveSession || _ending || _warningVisible) return;
    _resetIdleTimer();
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

  void _showIdleWarning() {
    if (!hasActiveSession || _ending || _warningVisible) return;

    final context = _navigatorKey?.currentState?.overlay?.context;
    if (context == null) {
      _resetIdleTimer();
      return;
    }

    _warningVisible = true;
    var secondsLeft = warningDuration.inSeconds;
    Timer? countdown;

    showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) {
          countdown ??= Timer.periodic(const Duration(seconds: 1), (timer) {
            if (secondsLeft <= 1) {
              timer.cancel();
              Navigator.of(dialogContext, rootNavigator: true).pop(false);
            } else {
              secondsLeft--;
              setDialogState(() {});
            }
          });

          return AlertDialog(
            title: const Text('Are you still there?'),
            content: Text(
              'Your session will end in $secondsLeft seconds due to inactivity.',
            ),
            actions: [
              FilledButton(
                onPressed: () =>
                    Navigator.of(dialogContext, rootNavigator: true).pop(true),
                child: const Text('Continue'),
              ),
            ],
          );
        },
      ),
    ).then((shouldContinue) async {
      countdown?.cancel();
      if (!hasActiveSession || _ending) return;

      _warningVisible = false;
      if (shouldContinue == true) {
        registerActivity();
      } else {
        await endSession(reason: 'idle_timeout');
      }
    }).catchError((_) {
      countdown?.cancel();
      if (hasActiveSession && !_ending) {
        _warningVisible = false;
        _resetIdleTimer();
      }
    });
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
      _warningVisible = false;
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
          'lastActivityAt': FieldValue.serverTimestamp(),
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
