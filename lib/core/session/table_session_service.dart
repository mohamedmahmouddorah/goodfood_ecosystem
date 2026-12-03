import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../firebase/firebase_environment.dart';
import 'customer_session_service.dart';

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
  }) async {
    if (tableNo <= 0 || sessionId.trim().isEmpty) {
      throw ArgumentError('A valid table number and session ID are required.');
    }

    await _stopLocalTimers();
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

    // A table has one tablet, so close any stale active session for this table.
    final existing = await _store
        .collection('table_sessions')
        .where('tableNo', isEqualTo: tableNo)
        .get();

    for (final document in existing.docs) {
      if (document.id != sessionId &&
          document.data()['status'] == 'active') {
        await document.reference.update({
          'status': 'ended',
          'endedAt': FieldValue.serverTimestamp(),
          'endReason': 'replaced',
        });
      }
    }

    final ref = _store.collection('table_sessions').doc(sessionId);
    await ref.set({
      'sessionId': sessionId,
      'tableNo': tableNo,
      'status': 'active',
      'startedAt': FieldValue.serverTimestamp(),
      'lastActivityAt': FieldValue.serverTimestamp(),
      'endedAt': null,
      'endReason': null,
    });

    _sessionDocumentId = ref.id;
    _sessionId = sessionId;
    _tableNo = tableNo;
    _ending = false;
    _warningVisible = false;
    _lastActivityWriteAt = null;

    _sessionSub = ref.snapshots().listen(
      (snapshot) {
        final data = snapshot.data();
        if (data == null || data['status'] != 'active') {
          _finishFromRemote();
        }
      },
      onError: (_) {
        // Local idle timeout remains active during transient listener failures.
      },
    );

    _resetIdleTimer();
    return sessionId;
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

  Future<void> _finishFromRemote() async {
    if (_ending || !hasActiveSession) return;
    _ending = true;
    await _finishLocally(signOutCustomer: true, returnToWelcome: true);
  }

  Future<void> _finishLocally({
    required bool signOutCustomer,
    required bool returnToWelcome,
  }) async {
    final hadSession = hasActiveSession;

    await _stopLocalTimers();
    await _sessionSub?.cancel();
    _sessionSub = null;
    _sessionDocumentId = null;
    _sessionId = null;
    _tableNo = null;
    _warningVisible = false;
    _lastActivityWriteAt = null;

    await CustomerSessionService.endCurrentSession();

    if (signOutCustomer && hadSession && _auth.currentUser?.isAnonymous == true) {
      try {
        await _auth.signOut();
      } catch (_) {}
    }

    final navigator = _navigatorKey?.currentState;
    if (returnToWelcome && hadSession && navigator != null) {
      navigator.pushNamedAndRemoveUntil('/welcome', (route) => false);
    }
    _ending = false;
  }

  Future<void> _stopLocalTimers() async {
    _idleTimer?.cancel();
    _idleTimer = null;
  }

  Future<void> dispose() async {
    await _stopLocalTimers();
    await _sessionSub?.cancel();
    _sessionSub = null;
  }
}
