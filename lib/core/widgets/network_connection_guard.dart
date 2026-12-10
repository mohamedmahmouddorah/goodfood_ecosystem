import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../firebase/firebase_environment.dart';

/// App-wide offline screen driven by Firestore's server/cache metadata.
/// It does not require an additional connectivity plugin.
class NetworkConnectionGuard extends StatefulWidget {
  const NetworkConnectionGuard({super.key, required this.child});

  final Widget child;

  @override
  State<NetworkConnectionGuard> createState() => _NetworkConnectionGuardState();
}

class _NetworkConnectionGuardState extends State<NetworkConnectionGuard> {
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _subscription;
  Timer? _offlineTimer;
  bool _offline = false;
  bool _checking = false;

  static const _offlineGracePeriod = Duration(seconds: 3);
  static const _retryTimeout = Duration(seconds: 8);

  @override
  void initState() {
    super.initState();
    _listenForConnection();
  }

  void _listenForConnection() {
    _subscription?.cancel();
    _subscription = FirebaseEnvironment.store
        .collection('meals')
        .limit(1)
        .snapshots(includeMetadataChanges: true)
        .listen(
      (snapshot) {
        if (!mounted) return;
        if (snapshot.metadata.isFromCache) {
          // Firestore commonly emits its local cache before the server result.
          // Wait briefly so this normal startup event does not flash an offline
          // screen during navigation.
          _scheduleOffline();
          return;
        }

        _cancelOfflineTimer();
        setState(() {
          _offline = false;
          _checking = false;
        });
      },
      onError: (Object error) {
        if (!mounted) return;
        final code = error is FirebaseException ? error.code : '';
        // Permission/configuration errors do not mean the device is offline.
        if (code == 'unavailable' ||
            code == 'network-request-failed' ||
            code == 'deadline-exceeded') {
          _scheduleOffline();
          if (_checking) setState(() => _checking = false);
        } else {
          _cancelOfflineTimer();
          setState(() => _checking = false);
        }
      },
    );
  }

  void _scheduleOffline() {
    if (_offline) return;
    _offlineTimer?.cancel();
    _offlineTimer = Timer(_offlineGracePeriod, () {
      _offlineTimer = null;
      if (!mounted) return;
      setState(() {
        _offline = true;
        _checking = false;
      });
    });
  }

  void _cancelOfflineTimer() {
    _offlineTimer?.cancel();
    _offlineTimer = null;
  }

  Future<void> _retry() async {
    setState(() => _checking = true);
    try {
      await FirebaseEnvironment.store
          .collection('meals')
          .limit(1)
          .get(const GetOptions(source: Source.server))
          .timeout(_retryTimeout);
      if (!mounted) return;
      _cancelOfflineTimer();
      setState(() {
        _offline = false;
        _checking = false;
      });
      _listenForConnection();
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _checking = false;
      });
      _scheduleOffline();
      _listenForConnection();
    }
  }

  @override
  void dispose() {
    _cancelOfflineTimer();
    _subscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_offline) return widget.child;
    final colors = Theme.of(context).colorScheme;
    return Stack(
      children: [
        Positioned.fill(child: widget.child),
        Positioned.fill(
          child: Material(
            color: colors.surface,
            child: SafeArea(
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(28),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.wifi_off_rounded, size: 58, color: colors.onSurfaceVariant),
                      const SizedBox(height: 18),
                      Text(
                        'No internet connection',
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          color: colors.onSurface,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Check your connection and try again.',
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 22),
                      FilledButton.icon(
                        onPressed: _checking ? null : _retry,
                        icon: _checking
                            ? const SizedBox(
                                width: 17,
                                height: 17,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Icon(Icons.refresh_rounded),
                        label: Text(_checking ? 'Checking...' : 'Retry'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
