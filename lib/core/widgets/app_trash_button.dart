import 'package:goodfood_ecosystem/core/theme/light_colors.dart';
import 'package:flutter/material.dart';

import '../localization/goodfood_localizations.dart';

class AppTrashButton extends StatelessWidget {
  const AppTrashButton({
    super.key,
    required this.label,
    required this.onPressed,
  });

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Align(
    alignment: AlignmentDirectional.centerEnd,
    child: IconButton(
      tooltip: context.tr(label),
      onPressed: onPressed,
      constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
      visualDensity: VisualDensity.standard,
      icon: Icon(
        Icons.delete_outline_rounded,
        color: const Color(0xFFEF4444).inTheme(context, LightColors.error),
        size: 24,
      ),
    ),
  );
}
