import 'package:flutter/material.dart';
import '../../data/models/meal_model.dart';
import 'menu_palette.dart';

class MealSelection {
  const MealSelection(this.options, this.price);
  final Map<String, String> options;
  final double price;
}

/// Adds category-specific customer choices when a meal has no matching groups saved yet.
MealModel mealWithDefaultChoices(MealModel meal) {
  // Admin-configured meals must show only the options explicitly selected.
  if (meal.customizationConfigured) return meal;
  final groups = [...meal.customizationGroups];
  bool has(String name) => groups.any((g) => g.name.toLowerCase() == name.toLowerCase());
  void add(
    String name,
    List<String> values, {
    bool required = false,
    bool multiple = false,
    int max = 1,
    Map<String, double> surcharges = const {},
  }) {
    if (has(name)) return;
    groups.add(MealOptionGroup(
      name: name,
      required: required,
      selectionType: multiple ? MealSelectionType.multiple : MealSelectionType.single,
      minSelections: required ? 1 : 0,
      maxSelections: max,
      options: values
          .map((value) => MealOption(
                name: value,
                priceAdjustment: surcharges[value] ?? 0.0,
              ))
          .toList(),
    ));
  }

  switch (meal.category) {
    case MealCategory.juices:
    case MealCategory.drinks:
      add('Size', ['S', 'M', 'L'], required: true, surcharges: {'L': 10.0});
      add('Sugar Level', ['No Sugar', 'Less Sugar', 'Regular', 'Extra Sugar']);
      add('Ice Level', ['No Ice', 'Less Ice', 'Regular']);
      break;
    case MealCategory.grills:
      add('Portion', ['Regular', 'Large'], required: true, surcharges: {'Large': 25.0});
      add('Spice Level', ['Mild', 'Medium', 'Spicy']);
      add('Doneness', ['Well Done', 'Medium', 'Medium Rare']);
      add('Side Dish', ['Rice', 'Fries', 'Grilled Vegetables']);
      add('Sauce', ['BBQ', 'Garlic', 'Tahini'], multiple: true, max: 2);
      break;
    case MealCategory.burgers:
      add('Patty', ['Single', 'Double'], required: true, surcharges: {'Double': 35.0});
      add('Cheese', ['No Cheese', 'Cheddar', 'Swiss'], surcharges: {'Cheddar': 8.0, 'Swiss': 8.0});
      add('Extras', ['Extra Patty', 'Extra Cheese', 'Bacon'], multiple: true, max: 3, surcharges: {'Extra Patty': 30.0, 'Extra Cheese': 10.0, 'Bacon': 15.0});
      add('Sauce', ['Classic', 'BBQ', 'Spicy']);
      break;
    case MealCategory.sandwiches:
      add('Bread Type', ['White', 'Brown', 'Brioche']);
      add('Size', ['Regular', 'Large'], surcharges: {'Large': 15.0});
      add('Spice Level', ['Mild', 'Medium', 'Spicy']);
      add('Extras', ['Extra Cheese', 'Extra Filling', 'Pickles'], multiple: true, max: 3, surcharges: {'Extra Cheese': 10.0, 'Extra Filling': 20.0});
      break;
    case MealCategory.pizza:
      add('Size', ['Small', 'Medium', 'Large'], required: true, surcharges: {'Medium': 20.0, 'Large': 40.0});
      add('Crust', ['Classic', 'Thin', 'Stuffed'], surcharges: {'Stuffed': 20.0});
      add('Extra Toppings', ['Mushrooms', 'Olives', 'Extra Cheese'], multiple: true, max: 3, surcharges: {'Extra Cheese': 10.0});
      break;
    case MealCategory.mainCourse:
      add('Portion', ['Regular', 'Large'], surcharges: {'Large': 20.0});
      add('Spice Level', ['Normal', 'Medium', 'Spicy'], required: true);
      add('Side Dish', ['Rice', 'Fries', 'Salad']);
      add('Sauce', ['Garlic', 'BBQ', 'Ranch']);
      break;
    case MealCategory.starters:
      add('Portion', ['Regular', 'Large'], surcharges: {'Large': 10.0});
      add('Dips', ['Garlic', 'BBQ', 'Ranch'], multiple: true, max: 3, surcharges: {'Garlic': 5.0, 'BBQ': 5.0, 'Ranch': 5.0});
      break;
    case MealCategory.salads:
      add('Dressing', ['Ranch', 'Caesar', 'Balsamic', 'No Dressing']);
      add('Add-ons', ['Chicken', 'Avocado', 'Extra Cheese'], multiple: true, max: 3, surcharges: {'Chicken': 25.0, 'Avocado': 15.0, 'Extra Cheese': 10.0});
      break;
    case MealCategory.desserts:
      add('Toppings', ['Chocolate', 'Caramel', 'Nuts'], multiple: true, max: 3, surcharges: {'Chocolate': 5.0, 'Caramel': 5.0, 'Nuts': 7.0});
      add('Extra Scoop', ['No', 'One extra scoop', 'Two extra scoops'], surcharges: {'One extra scoop': 12.0, 'Two extra scoops': 24.0});
      break;
  }
  // Apply the standard surcharges to legacy groups that were already saved
  // with zero adjustments. Explicit non-zero admin prices are never replaced.
  double defaultSurcharge(MealOptionGroup group, MealOption option) {
    final groupName = group.name.toLowerCase();
    final optionName = option.name.toLowerCase();
    if (groupName == 'size' && optionName == 'l') return 10.0;
    if (groupName == 'size' && optionName == 'large') return 15.0;
    if (groupName == 'portion' && optionName == 'large') {
      return meal.category == MealCategory.mainCourse ? 20.0 : 10.0;
    }
    if ((groupName == 'add-ons' || groupName == 'addons') && optionName == 'extra shot') return 15.0;
    if ((groupName == 'add-ons' || groupName == 'addons') && optionName == 'whipped cream') return 10.0;
    if (groupName == 'extras' && optionName == 'extra cheese') return 10.0;
    if (groupName == 'extras' && optionName == 'extra patty') return 25.0;
    if (groupName == 'dips' || groupName == 'toppings') {
      return optionName == 'nuts' ? 7.0 : 5.0;
    }
    if (groupName == 'extra scoop') {
      if (optionName == 'one extra scoop') return 12.0;
      if (optionName == 'two extra scoops') return 24.0;
    }
    return 0.0;
  }

  final pricedGroups = groups.map((group) {
    final pricedOptions = group.options.map((option) {
      if (option.priceAdjustment != 0) return option;
      final surcharge = defaultSurcharge(group, option);
      return surcharge == 0
          ? option
          : MealOption(name: option.name, priceAdjustment: surcharge);
    }).toList();
    return MealOptionGroup(
      name: group.name,
      options: pricedOptions,
      required: group.required,
      selectionType: group.selectionType,
      minSelections: group.minSelections,
      maxSelections: group.maxSelections,
    );
  }).toList();

  return pricedGroups.length == meal.customizationGroups.length &&
          pricedGroups.asMap().entries.every((entry) =>
              entry.value.options.asMap().entries.every((optionEntry) =>
                  optionEntry.value.priceAdjustment ==
                  meal.customizationGroups[entry.key].options[optionEntry.key].priceAdjustment))
      ? meal
      : meal.copyWith(customizationGroups: pricedGroups);
}

class MealCustomizationPicker extends StatefulWidget {
  const MealCustomizationPicker({
    super.key,
    required this.meal,
    this.onChanged,
    this.translate,
  });

  final MealModel meal;
  final ValueChanged<MealSelection>? onChanged;
  final String Function(String)? translate;

  @override
  State<MealCustomizationPicker> createState() =>
      MealCustomizationPickerState();
}

class MealCustomizationPickerState extends State<MealCustomizationPicker> {
  late final Map<String, String> _selected = {
    for (final group in widget.meal.customizationGroups)
      if (group.minSelections > 0 && group.options.isNotEmpty)
        group.name: group.options.take(group.minSelections).map((o) => o.name).join('|'),
  };

  Map<String, String> get selected => Map.unmodifiable(_selected);

  double get price => widget.meal.price +
      widget.meal.customizationGroups.fold<double>(0, (sum, group) {
        final selectedNames = (_selected[group.name] ?? '').split('|').where((v) => v.isNotEmpty).toSet();
        return sum + group.options
            .where((option) => selectedNames.contains(option.name))
            .fold<double>(0, (subtotal, option) => subtotal + option.priceAdjustment);
      });

  bool get isValid => widget.meal.customizationGroups.every((group) {
    final count = (_selected[group.name] ?? '').split('|').where((v) => v.isNotEmpty).length;
    return count >= group.minSelections && count <= group.maxSelections;
  });

  void _choose(MealOptionGroup group, String option) {
    final current = (_selected[group.name] ?? '').split('|').where((v) => v.isNotEmpty).toList();
    if (group.selectionType == MealSelectionType.single) {
      if (current.contains(option) && group.minSelections == 0) {
        _selected.remove(group.name);
      } else {
        _selected[group.name] = option;
      }
    } else {
      if (current.contains(option)) {
        current.remove(option);
      } else if (current.length < group.maxSelections) {
        current.add(option);
      }
      _selected[group.name] = current.join('|');
    }
    setState(() {});
    widget.onChanged?.call(MealSelection(selected, price));
  }

  @override
  Widget build(BuildContext context) {
    if (widget.meal.customizationGroups.isEmpty) {
      return const SizedBox.shrink();
    }

    final textColor = Theme.of(context).colorScheme.onSurface;
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    String label(String value) => widget.translate?.call(value) ?? value;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final group in widget.meal.customizationGroups) ...[
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: Text(
                  label(group.name),
                  style: TextStyle(
                    color: textColor,
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              if (group.minSelections > 0 || group.required)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: MenuPalette.gold.withValues(alpha: .12),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    label('REQUIRED'),
                    style: const TextStyle(
                      color: MenuPalette.gold,
                      fontSize: 9,
                      fontWeight: FontWeight.w800,
                      letterSpacing: .6,
                    ),
                  ),
                )
              else
                Text(
                  label('Optional'),
                  style: TextStyle(color: muted, fontSize: 11),
                ),
            ],
          ),
          if (group.selectionType == MealSelectionType.multiple)
            Padding(
              padding: const EdgeInsets.only(top: 3, bottom: 7),
              child: Text(
                label('Choose up to ${group.maxSelections}${group.minSelections > 0 ? ' (minimum ${group.minSelections})' : ''}'),
                style: TextStyle(color: muted, fontSize: 11),
              ),
            )
          else
            const SizedBox(height: 8),
          ...group.options.map((option) {
            final selected = (_selected[group.name] ?? '').split('|').contains(option.name);
            return Padding(
              padding: const EdgeInsets.only(bottom: 7),
              child: Material(
                color: selected
                    ? MenuPalette.gold.withValues(alpha: .10)
                    : Theme.of(context).colorScheme.surface,
                borderRadius: BorderRadius.circular(13),
                child: InkWell(
                  borderRadius: BorderRadius.circular(13),
                  onTap: () => _choose(group, option.name),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(13),
                      border: Border.all(
                        color: selected
                            ? MenuPalette.gold
                            : MenuPalette.border.withValues(alpha: .75),
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          selected
                              ? (group.selectionType == MealSelectionType.multiple ? Icons.check_box_rounded : Icons.radio_button_checked_rounded)
                              : (group.selectionType == MealSelectionType.multiple ? Icons.check_box_outline_blank_rounded : Icons.radio_button_off_rounded),
                          size: 19,
                          color: selected ? MenuPalette.gold : muted,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            label(option.name),
                            style: TextStyle(
                              color: textColor,
                              fontSize: 13,
                              fontWeight: selected
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                            ),
                          ),
                        ),
                        if (option.priceAdjustment != 0)
                          Text(
                            '${option.priceAdjustment > 0 ? '+' : ''}\$${option.priceAdjustment.toStringAsFixed(2)}',
                            style: TextStyle(
                              color: selected ? MenuPalette.gold : muted,
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          }),
        ],
      ],
    );
  }
}

Future<MealSelection?> showMealCustomizationSheet(
  BuildContext context,
  MealModel meal, {
  String Function(String)? translate,
  bool Function(MealSelection)? allowSelection,
}) async {
  if (meal.customizationGroups.isEmpty) {
    return MealSelection(const {}, meal.price);
  }

  final defaults = <String, String>{
    for (final group in meal.customizationGroups)
      if (group.minSelections > 0 && group.options.isNotEmpty)
        group.name: group.options.take(group.minSelections).map((o) => o.name).join('|'),
  };
  final defaultPrice = meal.price +
      meal.customizationGroups.fold<double>(0, (sum, group) {
        final chosen = (defaults[group.name] ?? '').split('|').where((v) => v.isNotEmpty).toSet();
        return sum + group.options.where((o) => chosen.contains(o.name))
            .fold<double>(0, (subtotal, option) => subtotal + option.priceAdjustment);
      });

  MealSelection? selection = MealSelection(defaults, defaultPrice);
  var note = '';
  String label(String value) => translate?.call(value) ?? value;
  return showModalBottomSheet<MealSelection>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: Theme.of(context).colorScheme.surface,
    builder: (sheetContext) => StatefulBuilder(
      builder: (context, setModalState) {
        return SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              20,
              8,
              20,
              20 + MediaQuery.viewInsetsOf(context).bottom,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  meal.name,
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                ),
                const SizedBox(height: 5),
                Text(
                  label('Make it yours'),
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 8),
                Flexible(
                  child: SingleChildScrollView(
                    child: MealCustomizationPicker(
                      key: ValueKey(meal.id),
                      meal: meal,
                      translate: translate,
                      onChanged: (value) =>
                          setModalState(() => selection = value),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  onChanged: (value) => note = value.trim(),
                  minLines: 2,
                  maxLines: 3,
                  maxLength: 160,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: InputDecoration(
                    labelText: label('Special notes (optional)'),
                    hintText: label('e.g. No onions, sauce on the side...'),
                    border: const OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 8),
                FilledButton(
                  onPressed: selection == null ||
                          (allowSelection != null && !allowSelection(selection!)) ||
                          meal.customizationGroups
                              .where((group) => group.minSelections > 0)
                              .any((group) =>
                                  (selection!.options[group.name] ?? '').split('|').where((v) => v.isNotEmpty).length < group.minSelections)
                      ? null
                      : () {
                          Navigator.pop(
                            context,
                            MealSelection(
                              {
                                ...selection!.options,
                                if (note.isNotEmpty) 'Notes': note,
                              },
                              selection!.price,
                            ),
                          );
                        },
                  child: Text(
                    '${label('Add to Cart')}  •  \$${(selection?.price ?? meal.price).toStringAsFixed(2)}',
                  ),
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
}
