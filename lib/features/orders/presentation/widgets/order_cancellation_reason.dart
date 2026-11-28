import 'package:goodfood_ecosystem/core/theme/light_colors.dart';
import 'package:flutter/material.dart';

import '../../../../core/localization/goodfood_localizations.dart';
import 'orders_palette.dart';

class OrderCancellationReason extends StatelessWidget {
  const OrderCancellationReason({super.key, required this.reason});

  final String? reason;

  @override
  Widget build(BuildContext context) {
    final savedReason = reason;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AppText(
          'Cancellation Reason',
          style: TextStyle(
            color: OrdersPalette.muted.inTheme(
              context,
              LightColors.secondaryText,
            ),
            fontSize: 13,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          savedReason != null && savedReason.trim().isNotEmpty
              ? savedReason
              : context.tr('No reason provided'),
          style: TextStyle(
            color: Colors.white.inTheme(context, LightColors.text),
            fontSize: 14,
          ),
        ),
      ],
    );
  }
}
