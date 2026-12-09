import 'package:flutter/material.dart';
import 'package:goodfood_ecosystem/core/theme/light_colors.dart';
import 'package:goodfood_ecosystem/features/notifications/data/models/app_notification.dart';
import 'package:goodfood_ecosystem/features/orders/presentation/widgets/orders_palette.dart';

class NotificationTile extends StatelessWidget {
  const NotificationTile({
    super.key,
    required this.notification,
    this.onTap,
  });

  final AppNotification notification;
  final VoidCallback? onTap;

  IconData _icon() {
    return switch (notification.type) {
      NotificationType.newOrder => Icons.receipt_long_rounded,
      NotificationType.orderAccepted ||
      NotificationType.orderPreparing => Icons.soup_kitchen_rounded,
      NotificationType.orderReady => Icons.check_circle_rounded,
      NotificationType.orderDelivered => Icons.delivery_dining_rounded,
      NotificationType.orderCanceled => Icons.cancel_rounded,
      NotificationType.newReview => Icons.star_rounded,
      NotificationType.paymentUpdated => Icons.payments_rounded,
      NotificationType.paymentReminder => Icons.payment_rounded,
      NotificationType.general => Icons.notifications_rounded,
    };
  }

  Color _iconColor(BuildContext context) {
    final gold = OrdersPalette.gold.inTheme(context, LightColors.goldText);
    return switch (notification.type) {
      NotificationType.newOrder => gold,
      NotificationType.orderAccepted ||
      NotificationType.orderPreparing => const Color(0xFF46C0F0),
      NotificationType.orderReady => const Color(0xFF22C55E),
      NotificationType.orderDelivered => const Color(0xFFC3B3FF),
      NotificationType.orderCanceled => const Color(0xFFEF4444),
      NotificationType.newReview => gold,
      NotificationType.paymentUpdated => gold,
      NotificationType.paymentReminder => gold,
      NotificationType.general => OrdersPalette.muted.inTheme(
          context,
          LightColors.secondaryText,
        ),
    };
  }

  @override
  Widget build(BuildContext context) {
    final text = Colors.white.inTheme(context, LightColors.text);
    final muted = OrdersPalette.muted.inTheme(context, LightColors.secondaryText);
    final surface = OrdersPalette.surface.inTheme(context, LightColors.surface);
    final border = OrdersPalette.border.inTheme(context, LightColors.border);
    final unread = !notification.read;
    final iconColor = _iconColor(context);

    final time = notification.createdAt.toLocal();
    final localizations = MaterialLocalizations.of(context);
    final timeLabel =
        '${localizations.formatTimeOfDay(TimeOfDay.fromDateTime(time))} · '
        '${localizations.formatMediumDate(time)}';

    return Material(
      color: unread
          ? surface
          : surface.withValues(alpha: 0.7),
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: unread
                  ? iconColor.withValues(alpha: 0.35)
                  : border.withValues(alpha: 0.6),
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: iconColor.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(_icon(), color: iconColor, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            notification.title,
                            softWrap: true,
                            style: TextStyle(
                              color: text,
                              fontSize: 14,
                              fontWeight:
                                  unread ? FontWeight.w700 : FontWeight.w600,
                            ),
                          ),
                        ),
                        if (unread)
                          Container(
                            width: 8,
                            height: 8,
                            margin: const EdgeInsetsDirectional.only(start: 6),
                            decoration: BoxDecoration(
                              color: iconColor,
                              shape: BoxShape.circle,
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      notification.body,
                      softWrap: true,
                      style: TextStyle(
                        color: muted,
                        fontSize: 12.5,
                        height: 1.35,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      timeLabel,
                      style: TextStyle(
                        color: muted.withValues(alpha: 0.85),
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
