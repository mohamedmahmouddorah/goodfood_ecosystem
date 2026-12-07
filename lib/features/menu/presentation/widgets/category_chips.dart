import 'package:goodfood_ecosystem/core/theme/light_colors.dart';
import 'package:goodfood_ecosystem/core/localization/goodfood_localizations.dart';
import 'package:flutter/material.dart';

import '../../data/models/meal_model.dart';
import 'menu_palette.dart';

/// Shared by the customer menu and the admin Menu Management screen.
/// `null` means "All".
class CategoryChips extends StatelessWidget {
  const CategoryChips({
    super.key,
    required this.selected,
    required this.onSelected,
  });

  final MealCategory? selected;
  final ValueChanged<MealCategory?> onSelected;

  static final List<MealCategory?> _items = [null, ...MealCategory.values];

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 42,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: _items.length,
        separatorBuilder: (_, _) => const SizedBox(width: 9),
        itemBuilder: (_, index) => _chip(context, _items[index]),
      ),
    );
  }

  Widget _chip(
    BuildContext context,
    MealCategory? category, {
    bool large = false,
  }) {
    final isSelected = category == selected;
    return Semantics(
      selected: isSelected,
      button: true,
      child: GestureDetector(
        onTap: () => onSelected(category),
        child: Container(
          padding: EdgeInsets.symmetric(
            horizontal: large ? 20 : 14,
            vertical: large ? 4 : 0,
          ),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: isSelected
                ? MenuPalette.gold.inTheme(context, LightColors.gold)
                : MenuPalette.surface.inTheme(context, LightColors.surface),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: isSelected
                  ? MenuPalette.gold.inTheme(context, LightColors.gold)
                  : MenuPalette.border.inTheme(context, LightColors.border),
            ),
          ),
          child: AppText(
            category?.label ?? 'All',
            style: TextStyle(
              color: isSelected
                  ? Colors.black.inTheme(context, LightColors.onGold)
                  : MenuPalette.muted.inTheme(
                      context,
                      LightColors.secondaryText,
                    ),
              fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
              fontSize: large ? 16 : 13,
            ),
          ),
        ),
      ),
    );
  }
}
