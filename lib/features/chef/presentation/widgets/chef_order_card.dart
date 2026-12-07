import 'package:goodfood_ecosystem/core/theme/light_colors.dart';
import 'package:flutter/material.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/localization/goodfood_localizations.dart';
import '../../../customer_order_management/data/models/order_model.dart';
import '../../../orders/presentation/widgets/order_status_badge.dart';
import '../../../orders/presentation/widgets/orders_palette.dart';

Color _chefStatusAccent(OrderStatus status) => switch (status) {
  OrderStatus.pending => const Color(0xFFD6A84F),
  OrderStatus.preparing => const Color(0xFF4B9DE8),
  OrderStatus.ready => const Color(0xFF36B879),
  OrderStatus.delivered => const Color(0xFF9B78D5),
  OrderStatus.canceled => const Color(0xFFE05D5D),
};

class ChefOrderCard extends StatelessWidget {
  const ChefOrderCard({
    super.key,
    required this.order,
    this.assignedChefName,
    this.onTap,
    this.onAccept,
    this.onReady,
    this.busy = false,
    this.historySummary = false,
  });

  final OrderModel order;
  final String? assignedChefName;
  final VoidCallback? onTap;
  final VoidCallback? onAccept;
  final VoidCallback? onReady;
  final bool busy;
  final bool historySummary;

  @override
  Widget build(BuildContext context) {
    final localizations = MaterialLocalizations.of(context);
    final created = order.createdAt.toLocal();
    final count = order.meals.fold<int>(0, (sum, item) => sum + item.quantity);
    final displayId = order.dispId.isEmpty ? order.docId : (order.dispId.startsWith('#') ? order.dispId : '#${order.dispId}');
    final text = Colors.white.inTheme(context, LightColors.text);
    final muted = OrdersPalette.muted.inTheme(context, LightColors.secondaryText);
    final accent = _chefStatusAccent(order.status);

    return Container(
      decoration: BoxDecoration(
        color: OrdersPalette.surface.inTheme(context, LightColors.surface),
        borderRadius: BorderRadius.circular(19),
        border: Border.all(color: OrdersPalette.border.inTheme(context, LightColors.border)),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: .16), blurRadius: 14, offset: const Offset(0, 5))],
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
                Wrap(spacing: 9, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
                  Text(displayId, style: TextStyle(color: text, fontSize: 19, fontWeight: FontWeight.w800)),
                  _tableBadge(context),
                  OrderStatusBadge(status: order.status),
                ]),
                const SizedBox(height: 8),
                Text('${localizations.formatMediumDate(created)} · ${localizations.formatTimeOfDay(TimeOfDay.fromDateTime(created))}', style: TextStyle(color: muted, fontSize: 11.5)),
                if (!historySummary && assignedChefName != null) ...[
                  const SizedBox(height: 9),
                  Row(mainAxisSize: MainAxisSize.min, children: [
                    Icon(Icons.soup_kitchen_rounded, size: 15, color: accent),
                    const SizedBox(width: 6),
                    Text(assignedChefName!, style: TextStyle(color: muted, fontSize: 12, fontWeight: FontWeight.w600)),
                  ]),
                ],
                if (!historySummary && order.meals.isNotEmpty) ...[
                  const SizedBox(height: 13),
                  Divider(height: 1, color: OrdersPalette.border.inTheme(context, LightColors.border)),
                  const SizedBox(height: 12),
                  for (final item in order.meals)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 11),
                      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(item.mealName, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(color: text, fontSize: 13.5, fontWeight: FontWeight.w700)),
                          if (item.optionsLabel.isNotEmpty) ...[
                            const SizedBox(height: 3),
                            Text(item.optionsLabel, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(color: muted, fontSize: 10.5)),
                          ],
                          if (item.specialNotes != null && item.specialNotes!.trim().isNotEmpty) ...[
                            const SizedBox(height: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                              decoration: BoxDecoration(color: AppColors.goldLight.withValues(alpha: .10), borderRadius: BorderRadius.circular(8), border: Border.all(color: AppColors.goldLight.withValues(alpha: .22))),
                              child: Row(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                                Icon(Icons.edit_note_rounded, size: 14, color: AppColors.goldLight.inTheme(context, LightColors.goldText)),
                                const SizedBox(width: 4),
                                Flexible(child: Text(item.specialNotes!, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(color: muted, fontSize: 10, height: 1.25))),
                              ]),
                            ),
                          ],
                        ])),
                        const SizedBox(width: 10),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                          decoration: BoxDecoration(color: AppColors.goldLight.withValues(alpha: .14), borderRadius: BorderRadius.circular(9)),
                          child: Text('×${item.quantity}', style: TextStyle(color: AppColors.goldLight.inTheme(context, LightColors.goldText), fontWeight: FontWeight.w900, fontSize: 13)),
                        ),
                      ]),
                    ),
                ],
                const SizedBox(height: 3),
                Row(children: [
                  Expanded(child: Text('$count ${count == 1 ? 'item' : 'items'}', style: TextStyle(color: muted, fontSize: 12, fontWeight: FontWeight.w600))),
                  Text('\$${order.total.toStringAsFixed(2)}', style: TextStyle(color: AppColors.goldLight.inTheme(context, LightColors.goldText), fontSize: 18, fontWeight: FontWeight.w900)),
                ]),
                if (historySummary) ...[
                  const SizedBox(height: 5),
                  Align(alignment: AlignmentDirectional.centerEnd, child: Icon(Directionality.of(context) == TextDirection.rtl ? Icons.chevron_left_rounded : Icons.chevron_right_rounded, color: muted)),
                ] else if (onAccept != null || onReady != null) ...[
                  const SizedBox(height: 13),
                  SizedBox(width: double.infinity, child: FilledButton.icon(
                    onPressed: busy ? null : onAccept ?? onReady,
                    icon: busy ? const SizedBox(width: 17, height: 17, child: CircularProgressIndicator(strokeWidth: 2)) : Icon(onAccept != null ? Icons.check_rounded : Icons.done_all_rounded, size: 18),
                    label: Text(onAccept != null ? 'Accept Order' : 'Mark Ready', style: const TextStyle(fontWeight: FontWeight.w800)),
                    style: FilledButton.styleFrom(
                      backgroundColor: onAccept != null ? AppColors.primaryGold.inTheme(context, LightColors.gold) : const Color(0xFF36B879),
                      foregroundColor: Colors.black,
                      disabledBackgroundColor: accent.withValues(alpha: .35),
                      minimumSize: const Size.fromHeight(46),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                  )),
                ],
              ]),
            ),
          )),
        ]),
      ),
    );
  }

  Widget _tableBadge(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
    decoration: BoxDecoration(color: OrdersPalette.gold.withValues(alpha: .11), borderRadius: BorderRadius.circular(30), border: Border.all(color: OrdersPalette.gold.withValues(alpha: .22))),
    child: Row(mainAxisSize: MainAxisSize.min, children: [
      Icon(Icons.table_restaurant_rounded, size: 13, color: OrdersPalette.gold.inTheme(context, LightColors.goldText)),
      const SizedBox(width: 5),
      Text('Table ${order.tableNo}', style: TextStyle(color: OrdersPalette.gold.inTheme(context, LightColors.goldText), fontSize: 11, fontWeight: FontWeight.w700)),
    ]),
  );
}
