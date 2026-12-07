import 'package:flutter/material.dart';
import 'package:goodfood_ecosystem/core/theme/light_colors.dart';
import '../../data/models/meal_model.dart';
import 'meal_image.dart';
import 'menu_palette.dart';

class MealCard extends StatelessWidget {
  const MealCard({
    super.key,
    required this.meal,
    required this.onTap,
    required this.onAdd,
  });

  final MealModel meal;
  final VoidCallback onTap;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final text = Colors.white.inTheme(context, LightColors.text);
    final muted = MenuPalette.muted.inTheme(context, LightColors.secondaryText);
    final surface = MenuPalette.surface.inTheme(context, LightColors.surface);
    final gold = MenuPalette.gold.inTheme(context, LightColors.goldText);

    return Material(
      color: surface,
      clipBehavior: Clip.antiAlias,
      borderRadius: BorderRadius.circular(22),
      child: InkWell(
        onTap: onTap,
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            border: Border.all(
              color: MenuPalette.border.inTheme(context, LightColors.border),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                flex: 6,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Hero(
                      tag: 'meal_${meal.id}',
                      child: MealImage(
                        url: meal.imageUrl,
                        localPath: meal.localImagePath,
                        width: double.infinity,
                        cacheWidth: 500,
                      ),
                    ),
                    Positioned(
                      top: 10,
                      left: 10,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: .62),
                          borderRadius: BorderRadius.circular(30),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: .16),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.star_rounded,
                                size: 14, color: Color(0xFFFFC15A)),
                            const SizedBox(width: 3),
                            Text(
                              meal.ratingCount == 0
                                  ? 'New'
                                  : meal.ratingAverage.toStringAsFixed(1),
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            if (meal.ratingCount > 0) ...[
                              const SizedBox(width: 3),
                              Text(
                                '(${meal.ratingCount})',
                                style: TextStyle(
                                  color: Colors.white.withValues(alpha: .75),
                                  fontSize: 10,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                    if (!meal.isAvailable)
                      Positioned.fill(
                        child: ColoredBox(
                          color: Colors.black.withValues(alpha: .48),
                          child: const Center(
                            child: Text(
                              'Currently unavailable',
                              style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              Expanded(
                flex: 4,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(13, 11, 13, 11),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        meal.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: text,
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Expanded(
                        child: Text(
                          meal.description.isEmpty
                              ? 'Freshly prepared for you'
                              : meal.description,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: muted,
                            height: 1.3,
                            fontSize: 11,
                          ),
                        ),
                      ),
                      Row(
                        children: [
                          Expanded(
                            child: FittedBox(
                              alignment: AlignmentDirectional.centerStart,
                              fit: BoxFit.scaleDown,
                              child: Text(
                                '\$${meal.price.toStringAsFixed(2)}',
                                style: TextStyle(
                                  color: gold,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 17,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Material(
                            color: meal.isAvailable
                                ? MenuPalette.gold.inTheme(
                                    context, LightColors.gold)
                                : muted.withValues(alpha: .25),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: InkWell(
                              onTap: meal.isAvailable ? onAdd : null,
                              borderRadius: BorderRadius.circular(12),
                              child: SizedBox(
                                width: 38,
                                height: 34,
                                child: Icon(
                                  Icons.add_rounded,
                                  color: Colors.black.inTheme(
                                    context, LightColors.onGold),
                                  size: 23,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
