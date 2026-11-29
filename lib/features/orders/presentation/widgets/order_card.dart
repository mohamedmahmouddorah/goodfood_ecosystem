import 'package:flutter/material.dart';
import 'package:goodfood_ecosystem/core/localization/goodfood_localizations.dart';
import '../../../customer_order_management/data/models/order_model.dart';
import '../../../menu/presentation/widgets/meal_image.dart';
import 'order_cancellation_reason.dart';
import 'order_status_badge.dart';
import 'orders_palette.dart';

class OrderCard extends StatelessWidget {
  const OrderCard({super.key, required this.order, this.onTap});
  final OrderModel order;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final count = order.meals.fold<int>(0, (sum, meal) => sum + meal.quantity);
    final date = order.createdAt.toLocal();
    final time = MaterialLocalizations.of(context).formatTimeOfDay(TimeOfDay.fromDateTime(date));
    final today = DateUtils.isSameDay(date, DateTime.now());
    final dateLabel = today
        ? 'Today, $time'
        : '${MaterialLocalizations.of(context).formatShortDate(date)}, $time';

    return Material(
      color: OrdersPalette.surface,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: OrdersPalette.border),
      ),
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 11),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Flexible(
                    flex: 0,
                    child: AppText(
                      order.dispId.isEmpty
                          ? 'Order'
                          : order.dispId.startsWith('#')
                              ? order.dispId
                              : '#${order.dispId}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: AppText(
                      'Table ${order.tableNo}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: OrdersPalette.muted,
                        fontSize: 11,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  OrderStatusBadge(status: order.status, compact: true),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                dateLabel,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: OrdersPalette.muted,
                  fontSize: 10,
                ),
              ),
              if (order.acceptedByChefName != null) ...[
                const SizedBox(height: 4),
                Text(
                  'Assigned to ${order.acceptedByChefName}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: OrdersPalette.gold,
                    fontSize: 10,
                  ),
                ),
              ],
              const SizedBox(height: 17),
              Row(
                children: [
                  if (order.meals.isNotEmpty) ...[
                    _mealStrip(),
                    const SizedBox(width: 9),
                  ],
                  Text(
                    '$count items',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: OrdersPalette.muted,
                      fontSize: 11,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    '\$${order.total.toStringAsFixed(2)}',
                    maxLines: 1,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (onTap != null) ...[
                    const SizedBox(width: 5),
                    Icon(
                      Directionality.of(context) == TextDirection.rtl
                          ? Icons.chevron_left_rounded
                          : Icons.chevron_right_rounded,
                      color: OrdersPalette.muted,
                      size: 20,
                    ),
                  ],
                ],
              ),
              if (order.status == OrderStatus.canceled) ...[
                const SizedBox(height: 8),
                OrderCancellationReason(reason: order.cancellationReason),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _mealStrip() {
    final meals = order.meals.take(3).toList();
    const imageWidth = 42.0;
    const imageHeight = 42.0;
    const overlap = 1.0;
    final width = imageWidth + (meals.length - 1) * (imageWidth - overlap);
    return SizedBox(
      width: width,
      height: imageHeight,
      child: Stack(
        children: [
          for (var index = 0; index < meals.length; index++)
            PositionedDirectional(
              start: index * (imageWidth - overlap),
              top: 0,
              child: Tooltip(
                message: meals[index].mealName,
                child: Container(
                  width: imageWidth,
                  height: imageHeight,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(7),
                    border: Border.all(color: OrdersPalette.surface, width: 1.2),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: MealImage(url: meals[index].mealImage, width: imageWidth, height: imageHeight, cacheWidth: 96),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
