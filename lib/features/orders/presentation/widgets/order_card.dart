import 'package:goodfood_ecosystem/core/theme/light_colors.dart';
import 'package:flutter/material.dart';
import '../../../customer_order_management/data/models/order_model.dart';
import '../../../menu/presentation/widgets/meal_image.dart';
import 'order_cancellation_reason.dart';
import 'order_status_badge.dart';
import 'orders_palette.dart';

Color _statusAccent(OrderStatus status) => switch (status) {
  OrderStatus.pending => const Color(0xFFD6A84F),
  OrderStatus.preparing => const Color(0xFF4B9DE8),
  OrderStatus.ready => const Color(0xFF36B879),
  OrderStatus.delivered => const Color(0xFF9B78D5),
  OrderStatus.canceled => const Color(0xFFE05D5D),
};

class OrderCard extends StatelessWidget {
  const OrderCard({super.key, required this.order, this.onTap, this.onCancel});
  final OrderModel order;
  final VoidCallback? onTap;
  final VoidCallback? onCancel;

  @override
  Widget build(BuildContext context) {
    final count = order.meals.fold<int>(0, (sum, meal) => sum + meal.quantity);
    final date = order.createdAt.toLocal();
    final localizations = MaterialLocalizations.of(context);
    final timestamp = '${localizations.formatMediumDate(date)} · ${localizations.formatTimeOfDay(TimeOfDay.fromDateTime(date))}';
    final text = Colors.white.inTheme(context, LightColors.text);
    final muted = OrdersPalette.muted.inTheme(context, LightColors.secondaryText);
    final accent = _statusAccent(order.status);

    return Container(
      decoration: BoxDecoration(
        color: OrdersPalette.surface.inTheme(context, LightColors.surface),
        borderRadius: BorderRadius.circular(19),
        border: Border.all(color: OrdersPalette.border.inTheme(context, LightColors.border)),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: .17), blurRadius: 15, offset: const Offset(0, 5))],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(19),
        child: Stack(children: [
          PositionedDirectional(start: 0, top: 0, bottom: 0, child: Container(width: 4, color: accent)),
          Material(color: Colors.transparent, child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(17, 15, 15, 15),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            order.dispId.isEmpty ? 'Order' : (order.dispId.startsWith('#') ? order.dispId : '#${order.dispId}'),
                            style: TextStyle(color: text, fontSize: 18, fontWeight: FontWeight.w800),
                          ),
                          _tablePill(context),
                          OrderStatusBadge(status: order.status),
                          _paymentBadge(context),
                        ],
                      ),
                    ),
                    if (onCancel != null)
                      Padding(
                        padding: const EdgeInsetsDirectional.only(start: 4),
                        child: IconButton(
                          tooltip: 'Cancel Order',
                          visualDensity: VisualDensity.compact,
                          constraints: const BoxConstraints.tightFor(width: 36, height: 36),
                          padding: EdgeInsets.zero,
                          onPressed: onCancel,
                          icon: const Icon(Icons.delete_outline_rounded, color: Color(0xFFE05D5D), size: 21),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 9),
                Text(timestamp, style: TextStyle(color: muted, fontSize: 11.5)),
                if (order.acceptedByChefName != null && order.acceptedByChefName!.trim().isNotEmpty) ...[
                  const SizedBox(height: 9),
                  Row(mainAxisSize: MainAxisSize.min, children: [
                    Icon(Icons.soup_kitchen_rounded, size: 15, color: accent),
                    const SizedBox(width: 6),
                    Text(order.acceptedByChefName!, style: TextStyle(color: muted, fontSize: 12, fontWeight: FontWeight.w600)),
                  ]),
                ],
                const SizedBox(height: 14),
                Divider(height: 1, color: OrdersPalette.border.inTheme(context, LightColors.border)),
                const SizedBox(height: 13),
                Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
                  if (order.meals.isNotEmpty) _thumbnails(context),
                  if (order.meals.isNotEmpty) const SizedBox(width: 11),
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('$count ${count == 1 ? 'item' : 'items'}', style: TextStyle(color: text, fontSize: 13, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 3),
                    Text('Order total', style: TextStyle(color: muted, fontSize: 10.5)),
                  ])),
                  const SizedBox(width: 8),
                  Text('\$${order.total.toStringAsFixed(2)}',
                    style: TextStyle(color: OrdersPalette.gold.inTheme(context, LightColors.goldText), fontSize: 20, fontWeight: FontWeight.w900)),
                  if (onTap != null) ...[
                    const SizedBox(width: 4),
                    Icon(Directionality.of(context) == TextDirection.rtl ? Icons.chevron_left_rounded : Icons.chevron_right_rounded, color: muted, size: 22),
                  ],
                ]),
                if (order.status == OrderStatus.canceled) ...[
                  const SizedBox(height: 12),
                  OrderCancellationReason(reason: order.cancellationReason),
                ],

              ]),
            ),
          )),
        ]),
      ),
    );
  }


  Widget _paymentBadge(BuildContext context) {
    final paid = order.isPaid;
    final color = paid ? const Color(0xFF36B879) : const Color(0xFFE05D5D);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .12),
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: color.withValues(alpha: .32)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            paid ? Icons.check_circle_rounded : Icons.pending_rounded,
            size: 12,
            color: color,
          ),
          const SizedBox(width: 5),
          Text(
            paid ? 'Paid' : 'Unpaid',
            style: TextStyle(
              color: color,
              fontSize: 10.5,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }

  Widget _tablePill(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
    decoration: BoxDecoration(color: OrdersPalette.gold.withValues(alpha: .11), borderRadius: BorderRadius.circular(30), border: Border.all(color: OrdersPalette.gold.withValues(alpha: .23))),
    child: Row(mainAxisSize: MainAxisSize.min, children: [
      Icon(Icons.table_restaurant_rounded, size: 13, color: OrdersPalette.gold.inTheme(context, LightColors.goldText)),
      const SizedBox(width: 5),
      Text('Table ${order.tableNo}', style: TextStyle(color: OrdersPalette.gold.inTheme(context, LightColors.goldText), fontSize: 11, fontWeight: FontWeight.w700)),
    ]),
  );

  Widget _thumbnails(BuildContext context) {
    final meals = order.meals.take(3).toList();
    return SizedBox(
      width: 38 + (meals.length - 1) * 27,
      height: 42,
      child: Stack(children: [
        for (var index = 0; index < meals.length; index++)
          PositionedDirectional(start: index * 27, top: 0, child: Container(
            width: 38, height: 42,
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(10), border: Border.all(color: OrdersPalette.surface.inTheme(context, LightColors.surface), width: 2), boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: .18), blurRadius: 5, offset: const Offset(0, 2))]),
            clipBehavior: Clip.antiAlias,
            child: MealImage(url: meals[index].mealImage, width: 38, height: 42, cacheWidth: 110),
          )),
      ]),
    );
  }
}
