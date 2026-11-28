import 'package:goodfood_ecosystem/core/theme/light_colors.dart';
import 'package:goodfood_ecosystem/core/localization/goodfood_localizations.dart';
import 'package:flutter/material.dart';

import 'menu_palette.dart';

class MenuMessage extends StatelessWidget {
  const MenuMessage({
    super.key,
    required this.icon,
    required this.message,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              color: MenuPalette.muted.inTheme(
                context,
                LightColors.secondaryText,
              ),
              size: 42,
            ),
            const SizedBox(height: 12),
            AppText(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: MenuPalette.muted.inTheme(
                  context,
                  LightColors.secondaryText,
                ),
              ),
            ),
            if (actionLabel != null) ...[
              const SizedBox(height: 12),
              TextButton(
                onPressed: onAction,
                child: AppText(
                  actionLabel!,
                  style: TextStyle(
                    color: MenuPalette.gold.inTheme(
                      context,
                      LightColors.goldText,
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
