import 'package:flutter/material.dart';
import 'package:goodfood_ecosystem/core/theme/light_colors.dart';
import 'package:goodfood_ecosystem/core/localization/goodfood_localizations.dart';
import '../../data/models/meal_model.dart';
import '../widgets/meal_image.dart';
import '../widgets/menu_palette.dart';
import '../widgets/meal_customization_picker.dart';

class MealDetailsScreen extends StatefulWidget {
  const MealDetailsScreen({super.key, required this.meal, required this.onAdd});

  final MealModel meal;
  final ValueChanged<MealSelection> onAdd;

  @override
  State<MealDetailsScreen> createState() => _MealDetailsScreenState();
}

class _MealDetailsScreenState extends State<MealDetailsScreen> {
  final _pickerKey = GlobalKey<MealCustomizationPickerState>();
  double? _selectedPrice;
  late final TextEditingController _notesController = TextEditingController();

  MealModel get _displayMeal => mealWithDefaultChoices(widget.meal);

  @override
  void dispose() {
    _notesController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final meal = _displayMeal;
    final text = Colors.white.inTheme(context, LightColors.text);
    final muted = MenuPalette.muted.inTheme(context, LightColors.secondaryText);
    final surface = MenuPalette.surface.inTheme(context, LightColors.surface);
    final price = _selectedPrice ?? _pickerKey.currentState?.price ?? meal.price;

    return Scaffold(
      backgroundColor: MenuPalette.bg.inTheme(context, LightColors.background),
      appBar: AppBar(
        elevation: 0,
        scrolledUnderElevation: 0,
        backgroundColor: MenuPalette.bg.inTheme(context, LightColors.background),
        foregroundColor: text,
        title: const AppText('Meal Details', maxLines: 1, overflow: TextOverflow.ellipsis),
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Container(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 14),
          decoration: BoxDecoration(
            color: surface,
            border: Border(
              top: BorderSide(
                color: MenuPalette.border.inTheme(context, LightColors.border),
              ),
            ),
          ),
          child: SizedBox(
            height: 78,
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 760),
                child: SizedBox(
                  width: double.infinity,
                  height: 54,
                  child: FilledButton(
                  onPressed: meal.isAvailable && (_pickerKey.currentState?.isValid ?? true)
                      ? () => widget.onAdd(
                            MealSelection(
                              {
                                ...?_pickerKey.currentState?.selected,
                                if (_notesController.text.trim().isNotEmpty)
                                  'Notes': _notesController.text.trim(),
                              },
                              _pickerKey.currentState?.price ?? meal.price,
                            ),
                          )
                      : null,
                  style: FilledButton.styleFrom(
                    backgroundColor: MenuPalette.gold.inTheme(context, LightColors.gold),
                    foregroundColor: Colors.black.inTheme(context, LightColors.onGold),
                    disabledBackgroundColor: muted.withValues(alpha: .25),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.shopping_bag_outlined, size: 20),
                      const SizedBox(width: 9),
                      Flexible(
                        child: Text(
                          meal.isAvailable
                              ? 'Add to cart  •  \$${price.toStringAsFixed(2)}'
                              : 'Currently unavailable',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ],
                  ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final isWide = constraints.maxWidth >= 800;
          final image = ClipRRect(
            borderRadius: BorderRadius.circular(24),
            child: AspectRatio(
              aspectRatio: isWide ? 1.05 : 1.42,
              child: Hero(
                tag: 'meal_${meal.id}',
                child: MealImage(
                  url: meal.imageUrl,
                  localPath: meal.localImagePath,
                  cacheWidth: 1000,
                ),
              ),
            ),
          );

          final information = _mealInformation(context, text, muted);
          final customization = meal.customizationGroups.isEmpty
              ? const SizedBox.shrink()
              : Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: surface,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: MenuPalette.border.inTheme(context, LightColors.border),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Customize your meal',
                        style: TextStyle(
                          color: text,
                          fontWeight: FontWeight.w800,
                          fontSize: 17,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        'Choose the options you prefer',
                        style: TextStyle(color: muted, fontSize: 12),
                      ),
                      const SizedBox(height: 8),
                      MealCustomizationPicker(
                        key: _pickerKey,
                        meal: meal,
                        onChanged: (selection) =>
                            setState(() => _selectedPrice = selection.price),
                      ),
                    ],
                  ),
                );

          final notesField = Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: surface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: MenuPalette.border.inTheme(context, LightColors.border),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Special notes',
                  style: TextStyle(
                    color: text,
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  'Any requests for this meal? (optional)',
                  style: TextStyle(color: muted, fontSize: 12),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _notesController,
                  minLines: 2,
                  maxLines: 4,
                  maxLength: 160,
                  textCapitalization: TextCapitalization.sentences,
                  style: TextStyle(color: text, fontSize: 13),
                  decoration: InputDecoration(
                    hintText: 'e.g. No onions, sauce on the side...',
                    hintStyle: TextStyle(color: muted, fontSize: 12),
                    filled: true,
                    fillColor: MenuPalette.bg.inTheme(context, LightColors.background),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(13),
                      borderSide: BorderSide(
                        color: MenuPalette.border.inTheme(context, LightColors.border),
                      ),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(13),
                      borderSide: BorderSide(
                        color: MenuPalette.border.inTheme(context, LightColors.border),
                      ),
                    ),
                    contentPadding: const EdgeInsets.all(13),
                  ),
                ),
              ],
            ),
          );

          return SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(18, 8, 18, 28),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1100),
                child: isWide
                    ? Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(flex: 11, child: image),
                          const SizedBox(width: 28),
                          Expanded(
                            flex: 10,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                information,
                                if (meal.customizationGroups.isNotEmpty) ...[
                                  const SizedBox(height: 22),
                                  customization,
                                ],
                                const SizedBox(height: 16),
                                notesField,
                              ],
                            ),
                          ),
                        ],
                      )
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          image,
                          const SizedBox(height: 22),
                          information,
                          if (meal.customizationGroups.isNotEmpty) ...[
                            const SizedBox(height: 22),
                            customization,
                          ],
                          const SizedBox(height: 16),
                          notesField,
                        ],
                      ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _mealInformation(BuildContext context, Color text, Color muted) {
    final meal = widget.meal;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            _tag(context, meal.category.label),
            if (meal.isAvailable)
              _tag(context, 'Freshly prepared', icon: Icons.check_circle_outline)
            else
              _tag(context, 'Unavailable', icon: Icons.info_outline),
          ],
        ),
        const SizedBox(height: 14),
        Text(
          meal.name,
          style: TextStyle(
            color: text,
            fontSize: 27,
            height: 1.15,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Text(
              '\$${meal.price.toStringAsFixed(2)}',
              style: TextStyle(
                color: MenuPalette.gold.inTheme(context, LightColors.goldText),
                fontSize: 23,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(width: 12),
            Container(
              width: 4,
              height: 4,
              decoration: BoxDecoration(
                color: muted,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 10),
            const Icon(Icons.star_rounded,
                color: Color(0xFFFFC15A), size: 19),
            const SizedBox(width: 4),
            Text(
              meal.ratingCount == 0
                  ? 'No ratings yet'
                  : '${meal.ratingAverage.toStringAsFixed(1)} (${meal.ratingCount})',
              style: TextStyle(color: muted, fontSize: 13),
            ),
          ],
        ),
        const SizedBox(height: 24),
        Text(
          'About this meal',
          style: TextStyle(
            color: text,
            fontSize: 17,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          meal.description.isEmpty
              ? context.tr('No description available.')
              : meal.description,
          style: TextStyle(color: muted, fontSize: 14, height: 1.65),
        ),
      ],
    );
  }

  Widget _tag(BuildContext context, String label, {IconData? icon}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
      decoration: BoxDecoration(
        color: MenuPalette.surface.inTheme(context, LightColors.surface),
        borderRadius: BorderRadius.circular(30),
        border: Border.all(
          color: MenuPalette.border.inTheme(context, LightColors.border),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 13, color: MenuPalette.gold.inTheme(context, LightColors.goldText)),
            const SizedBox(width: 5),
          ],
          Text(
            label,
            style: TextStyle(
              color: MenuPalette.gold.inTheme(context, LightColors.goldText),
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}
