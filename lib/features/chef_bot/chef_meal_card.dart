import 'package:flutter/material.dart';

import '../../core/localization/goodfood_localizations.dart';
import '../menu/data/models/meal_model.dart';
import '../menu/presentation/widgets/meal_image.dart';
import 'chef_menu_assistant.dart';

class ChefMealCard extends StatelessWidget {
  const ChefMealCard({
    super.key,
    required this.meal,
    required this.cached,
    required this.accent,
    required this.onAdd,
    this.onDetails,
  });

  final MealModel meal;
  final bool cached;
  final Color accent;
  final VoidCallback? onAdd;
  final VoidCallback? onDetails;

  static final _spaces = RegExp(r'\s+');
  static final _placeholder = RegExp(
    r'^(?:n\s*/?\s*a|none|null|test(?: description)?|tbd|description|no description(?: available)?|غير متاح|بدون وصف|لا يوجد وصف)$',
    caseSensitive: false,
  );
  static final _letters = RegExp(r'[a-z\u0621-\u064a]', caseSensitive: false);

  String? get _description {
    final text = meal.description.trim().replaceAll(_spaces, ' ');
    final sample = text.replaceAll(RegExp(r'^[.\s-]+|[.\s-]+$'), '');
    final letters = _letters
        .allMatches(sample)
        .map((match) => match[0]!.toLowerCase());
    if (_placeholder.hasMatch(sample) || letters.toSet().length < 2) {
      return null;
    }
    return text;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final minimum = ChefMenuAssistant.minimumPrice(meal);
    final variablePrice =
        minimum != meal.price ||
        !meal.customizationConfigured ||
        meal.customizationGroups.isNotEmpty;
    final amount = minimum.toStringAsFixed(2);
    final description = _description;
    final thumb = MediaQuery.sizeOf(context).width < 360 ? 80.0 : 88.0;
    final rating = meal.ratingCount > 0 && meal.ratingAverage.isFinite;
    return Card(
      margin: EdgeInsets.zero,
      color: colors.surfaceContainerLow,
      elevation: 0,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: colors.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(10, 10, 10, 4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox.square(
                  dimension: thumb,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(11),
                    child: MealImage(
                      url: meal.imageUrl,
                      localPath: meal.localImagePath,
                      width: thumb,
                      height: thumb,
                      cacheWidth: 176,
                      cacheHeight: 176,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        meal.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        variablePrice
                            ? '${context.tr('Price from')} $amount'
                            : amount,
                        style: theme.textTheme.labelLarge?.copyWith(
                          color: accent,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      if (rating || cached)
                        Wrap(
                          spacing: 6,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            if (rating)
                              Text.rich(
                                TextSpan(
                                  children: [
                                    WidgetSpan(
                                      alignment: PlaceholderAlignment.middle,
                                      child: Icon(
                                        Icons.star_rounded,
                                        size: 14,
                                        color: accent,
                                      ),
                                    ),
                                    TextSpan(
                                      text:
                                          ' ${meal.ratingAverage.toStringAsFixed(1)} (${meal.ratingCount})',
                                    ),
                                  ],
                                ),
                                style: theme.textTheme.labelSmall,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            if (cached)
                              Semantics(
                                label: context.tr('Availability unconfirmed'),
                                excludeSemantics: true,
                                child: AppText(
                                  'Unconfirmed',
                                  style: theme.textTheme.labelSmall,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                          ],
                        ),
                      if (description != null)
                        Text(
                          description,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                if (onDetails != null) ...[
                  Expanded(
                    child: TextButton(
                      onPressed: onDetails,
                      style: TextButton.styleFrom(
                        minimumSize: const Size(0, 48),
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                      ),
                      child: const AppText(
                        'View Details',
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                ],
                Expanded(
                  child: FilledButton.tonal(
                    onPressed: onAdd,
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(0, 48),
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      foregroundColor: accent,
                      backgroundColor: accent.withValues(alpha: .12),
                    ),
                    child: const AppText(
                      'Add to Cart',
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
