import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:goodfood_ecosystem/core/firebase/firebase_environment.dart';
import 'package:goodfood_ecosystem/features/notifications/data/models/app_notification.dart';
import 'package:goodfood_ecosystem/features/notifications/data/services/notifications_service.dart';

/// Keeps one notification stream alive for the signed-in user, independent
/// of the currently visible screen. This is what makes the sound work from
/// Menu, Orders, Chef and Admin pages without opening NotificationsScreen.
class NotificationSoundListener extends StatefulWidget {
  const NotificationSoundListener({super.key, required this.child});

  final Widget child;

  @override
  State<NotificationSoundListener> createState() =>
      _NotificationSoundListenerState();
}

class _NotificationSoundListenerState extends State<NotificationSoundListener> {
  final AudioPlayer _player = AudioPlayer();
  StreamSubscription<User?>? _authSubscription;
  StreamSubscription<List<AppNotification>>? _notificationSubscription;
  Set<String>? _previousIds;
  String? _activeUid;
  bool _audioUnlocked = false;
  bool _unlocking = false;

  @override
  void initState() {
    super.initState();
    _player.setReleaseMode(ReleaseMode.stop);
    _authSubscription =
        FirebaseAuth.instance.authStateChanges().listen(_handleAuthChange);
  }

  Future<void> _handleAuthChange(User? user) async {
    await _notificationSubscription?.cancel();
    _notificationSubscription = null;
    _previousIds = null;
    _activeUid = user?.uid;

    if (user == null) return;

    var role = NotificationRole.customer;
    try {
      final profile = await FirebaseEnvironment.store
          .collection('users')
          .doc(user.uid)
          .get();
      final roleName = profile.data()?['role']?.toString().toLowerCase();
      if (roleName == 'admin') {
        role = NotificationRole.admin;
      } else if (roleName == 'chef') {
        role = NotificationRole.chef;
      }
    } catch (error) {
      debugPrint('Notification role lookup failed: $error');
      // Customer sessions may not have a staff profile document.
    }

    if (!mounted || _activeUid != user.uid) return;

    _notificationSubscription = NotificationsService()
        .watch(role: role, userId: user.uid, limit: 100)
        .listen(
      (notifications) {
        if (!mounted || _activeUid != user.uid) return;
        final currentIds =
            notifications.map((notification) => notification.id).toSet();
        final previousIds = _previousIds;

        // Ignore the first snapshot (existing notifications). Only a newly
        // created unread document should produce a sound.
        final hasNewUnread = previousIds != null &&
            notifications.any((notification) =>
                !notification.read && !previousIds.contains(notification.id));

        _previousIds = currentIds;
        if (hasNewUnread) _playNotificationSound();
      },
      onError: (error) =>
          debugPrint('Notification sound stream failed: $error'),
    );
  }

  /// Browsers block audio until the user interacts with the page. A silent
  /// play on the first pointer interaction unlocks the audio context.
  Future<void> _unlockAudio() async {
    if (_audioUnlocked || _unlocking) return;
    _unlocking = true;
    try {
      await _player.setVolume(0);
      await _player.play(
        AssetSource('sounds/notification_chime.wav'),
        volume: 0,
      );
      await _player.stop();
      await _player.setVolume(0.42);
      _audioUnlocked = true;
    } catch (error) {
      debugPrint('Notification audio unlock failed: $error');
    } finally {
      _unlocking = false;
    }
  }

  Future<void> _playNotificationSound() async {
    try {
      if (!_audioUnlocked) {
        // The next user gesture will unlock audio; do not try to bypass the
        // browser's autoplay policy.
        return;
      }
      await _player.stop();
      await _player.play(
        AssetSource('sounds/notification_chime.wav'),
        volume: 0.42,
      );
      await HapticFeedback.lightImpact();
    } catch (error) {
      debugPrint('Notification sound playback failed: $error');
    }
  }

  @override
  void dispose() {
    _authSubscription?.cancel();
    _notificationSubscription?.cancel();
    _player.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (_) => _unlockAudio(),
      child: widget.child,
    );
  }
}
