import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../menu/data/models/meal_model.dart';
import 'chef_meal_card.dart';

class ChefMealCarousel extends StatelessWidget {
  const ChefMealCarousel({
    super.key,
    required this.scrollKey,
    required this.meals,
    required this.cached,
    required this.accent,
    required this.onAdd,
    required this.onDetails,
  });

  final PageStorageKey<String> scrollKey;
  final List<MealModel> meals;
  final bool cached;
  final Color accent;
  final ValueChanged<MealModel>? onAdd;
  final ValueChanged<MealModel> onDetails;

  @override
  Widget build(BuildContext context) {
    Widget card(MealModel meal) => ChefMealCard(
      key: ValueKey(meal.id),
      meal: meal,
      cached: cached,
      accent: accent,
      onAdd: onAdd == null ? null : () => onAdd!(meal),
      onDetails: () => onDetails(meal),
    );

    if (meals.length == 1) {
      return Align(
        alignment: AlignmentDirectional.centerStart,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 380),
          child: card(meals.single),
        ),
      );
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        final viewport = constraints.maxWidth;
        final width = math.min(
          340.0,
          viewport >= 420
              ? viewport * .63
              : math.max(viewport - 34, viewport * .82),
        );
        final behavior = ScrollConfiguration.of(context);
        return ScrollConfiguration(
          behavior: behavior.copyWith(
            dragDevices: {...behavior.dragDevices, PointerDeviceKind.mouse},
          ),
          child: SingleChildScrollView(
            key: scrollKey,
            primary: false,
            scrollDirection: Axis.horizontal,
            child: Row(
              spacing: 10,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final meal in meals)
                  SizedBox(width: width, child: card(meal)),
              ],
            ),
          ),
        );
      },
    );
  }
}
