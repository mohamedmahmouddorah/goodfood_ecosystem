import 'package:goodfood_ecosystem/core/theme/light_colors.dart';
import 'package:goodfood_ecosystem/core/localization/goodfood_localizations.dart';
import 'package:flutter/material.dart';

import '../../data/models/meal_model.dart';
import 'meal_image.dart';
import 'menu_palette.dart';

class AdminMealTile extends StatelessWidget {
  const AdminMealTile({
    super.key,
    required this.meal,
    required this.onTap,
    required this.onToggle,
    required this.onDelete,
  });

  final MealModel meal;
  final VoidCallback onTap;
  final ValueChanged<bool> onToggle;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: MenuPalette.surface.inTheme(context, LightColors.surface),
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: MenuPalette.border.inTheme(context, LightColors.border),
        ),
      ),
      child: InkWell(
        onTap: onTap,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final narrow = constraints.maxWidth < 220;
            final compact = constraints.maxWidth < 340;
            return Padding(
              padding: EdgeInsets.all(narrow ? 6 : 10),
              child: compact
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: MealImage(
                            url: meal.imageUrl,
                            localPath: meal.localImagePath,
                            width: double.infinity,
                            height: narrow ? 72 : 100,
                            cacheWidth: 400,
                          ),
                        ),
                        SizedBox(height: narrow ? 4 : 8),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    meal.name,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: Colors.white.inTheme(
                                        context,
                                        LightColors.text,
                                      ),
                                      fontSize: 15,
                                    ),
                                  ),
                                  AppText(
                                    '\$${meal.price.toStringAsFixed(2)}',
                                    style: TextStyle(
                                      color: MenuPalette.muted.inTheme(
                                        context,
                                        LightColors.secondaryText,
                                      ),
                                      fontSize: 14,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (narrow)
                              Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Transform.scale(
                                    scale: 0.7,
                                    child: _availabilitySwitch(context),
                                  ),
                                  SizedBox(
                                    width: 32,
                                    height: 32,
                                    child: IconButton(
                                      onPressed: onDelete,
                                      tooltip: context.tr('Delete meal'),
                                      padding: EdgeInsets.zero,
                                      visualDensity: VisualDensity.compact,
                                      icon: Icon(
                                        Icons.delete_outline,
                                        color: Colors.redAccent.inTheme(
                                          context,
                                          LightColors.error,
                                        ),
                                        size: 20,
                                      ),
                                    ),
                                  ),
                                ],
                              )
                            else ...[
                              _availabilitySwitch(context),
                              _deleteButton(context),
                            ],
                          ],
                        ),
                        if (!narrow) ...[
                          const SizedBox(height: 4),
                          Align(
                            alignment: Alignment.centerRight,
                            child: AppText(
                              meal.isAvailable
                                  ? 'Visible to customers'
                                  : 'Hidden from customers',
                              style: TextStyle(
                                color: MenuPalette.muted.inTheme(
                                  context,
                                  LightColors.secondaryText,
                                ),
                                fontSize: 12,
                              ),
                            ),
                          ),
                        ],
                      ],
                    )
                  : Row(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: MealImage(
                            url: meal.imageUrl,
                            localPath: meal.localImagePath,
                            width: 56,
                            height: 56,
                            cacheWidth: 150,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                meal.name,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: Colors.white.inTheme(
                                    context,
                                    LightColors.text,
                                  ),
                                  fontSize: 15,
                                ),
                              ),
                              const SizedBox(height: 4),
                              AppText(
                                '\$${meal.price.toStringAsFixed(2)}',
                                style: TextStyle(
                                  color: MenuPalette.muted.inTheme(
                                    context,
                                    LightColors.secondaryText,
                                  ),
                                  fontSize: 14,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            _availabilitySwitch(context),
                            AppText(
                              meal.isAvailable ? 'Visible' : 'Hidden',
                              style: TextStyle(
                                color: MenuPalette.muted.inTheme(
                                  context,
                                  LightColors.secondaryText,
                                ),
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ),
                        _deleteButton(context),
                      ],
                    ),
            );
          },
        ),
      ),
    );
  }

  Widget _availabilitySwitch(BuildContext context) => Switch(
    value: meal.isAvailable,
    onChanged: onToggle,
    thumbColor: WidgetStatePropertyAll(
      Colors.white.inTheme(context, LightColors.text),
    ),
    trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
    trackColor: WidgetStateProperty.resolveWith(
      (states) => states.contains(WidgetState.selected)
          ? MenuPalette.success.inTheme(context, LightColors.success)
          : const Color(0xFF3A4A52).inTheme(context, LightColors.border),
    ),
  );

  Widget _deleteButton(BuildContext context) => IconButton(
    onPressed: onDelete,
    tooltip: context.tr('Delete meal'),
    visualDensity: VisualDensity.compact,
    icon: Icon(
      Icons.delete_outline,
      color: Colors.redAccent.inTheme(context, LightColors.error),
    ),
  );
}
