import 'package:flutter/material.dart';

import '../../core/localization/goodfood_localizations.dart';
import '../customer_order_management/data/models/order_model.dart';
import '../orders/presentation/widgets/order_status_badge.dart';
import 'chef_order_assistant.dart';
import 'chef_order_progress.dart';

class ChefOrderCard extends StatelessWidget {
  const ChefOrderCard({
    super.key,
    required this.order,
    required this.accent,
    required this.onDetails,
    this.onSelect,
    this.showNotes = false,
  });

  final OrderModel order;
  final Color accent;
  final VoidCallback onDetails;
  final VoidCallback? onSelect;
  final bool showNotes;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final id = orderDisplayId(order);
    final total = order.total;
    final localizations = MaterialLocalizations.of(context);
    final created = order.createdAt.toLocal();
    final notes = order.notes?.trim();
    final itemNotes = order.meals.where((item) => item.specialNotes != null);
    return Card(
      margin: const EdgeInsets.only(top: 10),
      elevation: 0,
      color: colors.surfaceContainerLow,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: colors.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 10,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  '${context.tr('Order')} #$id',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                OrderStatusBadge(status: order.status),
              ],
            ),
            const SizedBox(height: 9),
            ChefOrderProgress(status: order.status, accent: accent),
            if (hasOrderDate(order))
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  '${localizations.formatMediumDate(created)} · ${localizations.formatTimeOfDay(TimeOfDay.fromDateTime(created))}',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ),
            const SizedBox(height: 8),
            if (order.meals.isEmpty)
              const AppText('No items are listed for this order.'),
            for (final meal in order.meals)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('${localizations.formatDecimal(meal.quantity)}×'),
                    const SizedBox(width: 8),
                    Expanded(child: Text(meal.mealName)),
                  ],
                ),
              ),
            const SizedBox(height: 6),
            if (total.isFinite)
              Text(
                '${context.tr('Order total')}  \$${total.toStringAsFixed(2)}',
                style: theme.textTheme.titleSmall?.copyWith(color: accent),
              )
            else
              const AppText('The saved total is unavailable.'),
            if (showNotes) ...[
              const SizedBox(height: 8),
              const AppText('Order Notes'),
              if ((notes == null || notes.isEmpty) && itemNotes.isEmpty)
                const AppText('There are no saved notes.'),
              if (notes != null && notes.isNotEmpty) Text(notes),
              for (final item in itemNotes)
                Text('${item.mealName} · ${item.specialNotes}'),
            ],
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                if (onSelect != null)
                  FilledButton.tonal(
                    onPressed: onSelect,
                    child: const AppText('Select order'),
                  ),
                OutlinedButton.icon(
                  onPressed: onDetails,
                  icon: const Icon(Icons.receipt_long_outlined, size: 18),
                  label: const AppText('View Details'),
                  style: OutlinedButton.styleFrom(foregroundColor: accent),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
