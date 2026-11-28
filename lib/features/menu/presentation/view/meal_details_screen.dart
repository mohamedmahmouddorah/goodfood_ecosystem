import 'package:goodfood_ecosystem/core/theme/light_colors.dart';
import 'package:goodfood_ecosystem/core/widgets/language_toggle.dart';
import 'package:goodfood_ecosystem/core/localization/goodfood_localizations.dart';
import 'package:flutter/material.dart';

import '../../data/models/meal_model.dart';
import '../widgets/meal_image.dart';
import '../widgets/menu_palette.dart';

class MealDetailsScreen extends StatelessWidget {
  const MealDetailsScreen({super.key, required this.meal, required this.onAdd});

  final MealModel meal;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: MenuPalette.bg.inTheme(context, LightColors.background),
      appBar: AppBar(
        actions: const [LanguageToggle()],
        backgroundColor: MenuPalette.bg.inTheme(
          context,
          LightColors.background,
        ),
        foregroundColor: Colors.white.inTheme(context, LightColors.text),
        title: const AppText(
          'Meal Details',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final isWide = constraints.maxWidth >= 760;
          final image = ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: Hero(
              tag: 'meal_${meal.id}',
              child: AspectRatio(
                aspectRatio: isWide ? 1.45 : 1.25,
                child: MealImage(
                  url: meal.imageUrl,
                  localPath: meal.localImagePath,
                  cacheWidth: 900,
                ),
              ),
            ),
          );
          final details = _mealInformation(context);

          return SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1000),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    image,
                    const SizedBox(height: 22),
                    details,
                    const SizedBox(height: 24),
                    Center(
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          maxWidth: isWide ? 500 : double.infinity,
                        ),
                        child: SizedBox(
                          width: double.infinity,
                          height: 52,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: context.usesLightColors
                                  ? const LinearGradient(
                                      begin: Alignment.topCenter,
                                      end: Alignment.bottomCenter,
                                      colors: [
                                        LightColors.gold,
                                        LightColors.gold,
                                      ],
                                    )
                                  : MenuPalette.goldGradient,
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: FilledButton.icon(
                              onPressed: onAdd,
                              icon: Icon(
                                Icons.add_shopping_cart,
                                color: Colors.black.inTheme(
                                  context,
                                  LightColors.onGold,
                                ),
                              ),
                              label: AppText(
                                'Add to Cart',
                                style: TextStyle(
                                  color: Colors.black.inTheme(
                                    context,
                                    LightColors.onGold,
                                  ),
                                  fontSize: 16,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              style: FilledButton.styleFrom(
                                backgroundColor: Colors.transparent,
                                foregroundColor: Colors.black.inTheme(
                                  context,
                                  LightColors.onGold,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(16),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _mealInformation(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        meal.name,
        style: TextStyle(
          color: Colors.white.inTheme(context, LightColors.text),
          fontSize: 24,
          fontWeight: FontWeight.w600,
        ),
      ),
      const SizedBox(height: 12),
      AppText(
        '\$${meal.price.toStringAsFixed(2)}',
        style: TextStyle(
          color: MenuPalette.gold.inTheme(context, LightColors.goldText),
          fontSize: 20,
          fontWeight: FontWeight.w600,
        ),
      ),
      const SizedBox(height: 10),
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: MenuPalette.surface.inTheme(context, LightColors.surface),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: MenuPalette.border.inTheme(context, LightColors.border),
          ),
        ),
        child: AppText(
          meal.category.label,
          style: TextStyle(
            color: MenuPalette.muted.inTheme(
              context,
              LightColors.secondaryText,
            ),
          ),
        ),
      ),
      const SizedBox(height: 22),
      AppText(
        'Description',
        style: TextStyle(
          color: Colors.white.inTheme(context, LightColors.text),
          fontSize: 17,
          fontWeight: FontWeight.w500,
        ),
      ),
      const SizedBox(height: 8),
      Text(
        meal.description.isEmpty
            ? context.tr('No description available.')
            : meal.description,
        style: TextStyle(
          color: MenuPalette.muted.inTheme(context, LightColors.secondaryText),
          fontSize: 15,
          height: 1.55,
        ),
      ),
    ],
  );
}
