import 'package:flutter/material.dart';

import '../../core/localization/goodfood_localizations.dart';
import '../customer_order_management/data/models/order_model.dart';

class ChefOrderProgress extends StatelessWidget {
  const ChefOrderProgress({
    super.key,
    required this.status,
    required this.accent,
  });

  final OrderStatus? status;
  final Color accent;

  static const _stages = [
    (OrderStatus.pending, 'Pending'),
    (OrderStatus.preparing, 'Preparing'),
    (OrderStatus.ready, 'Ready'),
    (OrderStatus.delivered, 'Delivered'),
  ];

  @override
  Widget build(BuildContext context) {
    if (status == OrderStatus.canceled) {
      return const AppText('Order was cancelled');
    }
    final current = _stages.indexWhere((stage) => stage.$1 == status);
    if (current < 0) return const AppText('Order status unavailable');
    final colors = Theme.of(context).colorScheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 4,
      children: [
        for (final (index, stage) in _stages.indexed)
          Expanded(
            child: Semantics(
              selected: index == current,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    height: index == current ? 5 : 3,
                    margin: EdgeInsets.only(bottom: index == current ? 4 : 6),
                    decoration: BoxDecoration(
                      color: index <= current ? accent : colors.outlineVariant,
                      borderRadius: BorderRadius.circular(5),
                    ),
                  ),
                  AppText(
                    stage.$2,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: index == current
                          ? accent
                          : colors.onSurfaceVariant,
                      fontWeight: index == current
                          ? FontWeight.bold
                          : FontWeight.normal,
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
