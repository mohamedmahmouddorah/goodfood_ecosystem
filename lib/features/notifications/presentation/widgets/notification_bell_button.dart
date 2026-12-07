import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:goodfood_ecosystem/core/theme/light_colors.dart';
import 'package:goodfood_ecosystem/features/notifications/data/models/app_notification.dart';
import 'package:goodfood_ecosystem/features/notifications/data/services/notifications_service.dart';
import 'package:goodfood_ecosystem/features/notifications/presentation/view/notifications_screen.dart';

/// Live unread badge and entry point shared by customer, chef and admin shells.
class NotificationBellButton extends StatelessWidget {
  const NotificationBellButton({super.key, required this.role, this.onPressed});

  final NotificationRole role;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final userId = FirebaseAuth.instance.currentUser?.uid;
    final stream = NotificationsService().watchUnreadCount(role: role, userId: userId);
    final color = Colors.white.inTheme(context, LightColors.text);

    return StreamBuilder<int>(
      stream: stream,
      initialData: 0,
      builder: (context, snapshot) {
        final count = snapshot.data ?? 0;
        return IconButton(
          tooltip: 'Notifications${count > 0 ? ', $count unread' : ''}',
          onPressed: onPressed ?? () => Navigator.of(context).push<void>(
            MaterialPageRoute<void>(
              builder: (_) => NotificationsScreen(role: role, userId: userId),
            ),
          ),
          icon: Stack(clipBehavior: Clip.none, children: [
            Icon(Icons.notifications_none_rounded, color: color, size: 25),
            if (count > 0)
              PositionedDirectional(
                top: -5,
                end: -7,
                child: Container(
                  constraints: const BoxConstraints(minWidth: 17, minHeight: 17),
                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                  decoration: BoxDecoration(color: const Color(0xFFE05252), borderRadius: BorderRadius.circular(20), border: Border.all(color: const Color(0xFF17191D), width: 1.5)),
                  child: Text(count > 99 ? '99+' : '$count', textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.w800)),
                ),
              ),
          ]),
        );
      },
    );
  }
}
