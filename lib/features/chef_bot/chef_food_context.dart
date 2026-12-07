import '../menu/data/models/meal_model.dart';

enum ChefSpicePreference { spicy, mild }

/// Session-only food preferences. Order identity and messages stay outside it.
class ChefFoodContext {
  const ChefFoodContext({
    this.categories = const {},
    this.budget,
    this.currencyCaution = false,
    this.wanted = const {},
    this.excluded = const {},
    this.spice,
    this.light = false,
    this.cheapest = false,
    this.lastRecommendedIds = const [],
    this.rejectedIds = const {},
    this.displayedIds = const {},
    this.searchedCategories = const {},
  });

  final Set<MealCategory> categories;
  final double? budget;
  final bool currencyCaution;
  final Set<String> wanted;
  final Set<String> excluded;
  final ChefSpicePreference? spice;
  final bool light;
  final bool cheapest;
  final List<String> lastRecommendedIds;
  final Set<String> rejectedIds;
  final Set<String> displayedIds;
  final Set<MealCategory> searchedCategories;

  bool get hasFoodPreferences =>
      categories.isNotEmpty ||
      wanted.isNotEmpty ||
      excluded.isNotEmpty ||
      spice != null ||
      light ||
      cheapest;

  ChefFoodContext withRecommendations(Iterable<String> ids) {
    final batch = ids.toList(growable: false);
    return copyWith(
      lastRecommendedIds: batch,
      displayedIds: {...displayedIds, ...batch},
    );
  }

  ChefFoodContext copyWith({
    Set<MealCategory>? categories,
    List<String>? lastRecommendedIds,
    Set<String>? displayedIds,
    Set<MealCategory>? searchedCategories,
    bool? cheapest,
  }) => ChefFoodContext(
    categories: categories ?? this.categories,
    budget: budget,
    currencyCaution: currencyCaution,
    wanted: wanted,
    excluded: excluded,
    spice: spice,
    light: light,
    cheapest: cheapest ?? this.cheapest,
    lastRecommendedIds: lastRecommendedIds ?? this.lastRecommendedIds,
    rejectedIds: rejectedIds,
    displayedIds: displayedIds ?? this.displayedIds,
    searchedCategories: searchedCategories ?? this.searchedCategories,
  );

  Map<String, Object?> toJson() => {
    'categories': categories.map((item) => item.name).toList(),
    'budget': budget,
    'currency': currencyCaution,
    'wanted': wanted.toList(),
    'excluded': excluded.toList(),
    'spice': spice?.name,
    'light': light,
    'cheapest': cheapest,
    'last': lastRecommendedIds,
    'rejected': rejectedIds.toList(),
    'displayed': displayedIds.toList(),
    'searched': searchedCategories.map((item) => item.name).toList(),
  };

  factory ChefFoodContext.fromJson(Map<String, dynamic> json) {
    List<String> strings(String key) => (json[key] as List).cast<String>();
    Set<MealCategory> categories(String key) =>
        strings(key).map(MealCategory.values.byName).toSet();
    return ChefFoodContext(
      categories: categories('categories'),
      budget: (json['budget'] as num?)?.toDouble(),
      currencyCaution: json['currency'] as bool,
      wanted: strings('wanted').toSet(),
      excluded: strings('excluded').toSet(),
      spice: json['spice'] == null
          ? null
          : ChefSpicePreference.values.byName(json['spice'] as String),
      light: json['light'] as bool,
      cheapest: json['cheapest'] as bool,
      lastRecommendedIds: strings('last'),
      rejectedIds: strings('rejected').toSet(),
      displayedIds: strings('displayed').toSet(),
      searchedCategories: categories('searched'),
    );
  }
}

/// An optional future provider can re-rank eligible IDs. Local menu data and
/// existing Cart validation remain authoritative.
abstract interface class ChefRecommendationProvider {
  Future<List<String>> rank({
    required List<String> candidateIds,
    required ChefFoodContext preferences,
  });
}
