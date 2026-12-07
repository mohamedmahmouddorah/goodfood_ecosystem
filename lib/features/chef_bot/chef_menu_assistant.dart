import '../menu/data/models/meal_model.dart';
import '../menu/presentation/widgets/meal_customization_picker.dart';
import 'chef_food_context.dart';

enum ChefMenuOutcome {
  category,
  budget,
  preferences,
  exhausted,
  empty,
  unavailable,
}

class ChefMenuReply {
  const ChefMenuReply(
    this.message, {
    this.meals = const [],
    this.budget,
    this.ingredientCaution = false,
    this.currencyCaution = false,
    this.menuCategories = const [],
    this.outcome,
  });

  final String message;
  final List<MealModel> meals;
  final double? budget;
  final bool ingredientCaution;
  final bool currencyCaution;
  final List<MealCategory> menuCategories;
  final ChefMenuOutcome? outcome;

  ChefMenuReply withMessage(String value) => ChefMenuReply(
    value,
    meals: meals,
    budget: budget,
    ingredientCaution: ingredientCaution,
    currencyCaution: currencyCaution,
    menuCategories: menuCategories,
    outcome: outcome,
  );
}

class ChefFoodRequest {
  const ChefFoodRequest({
    required this.text,
    required this.preferences,
    this.asksForMeals = false,
    this.more = false,
    this.immediate,
    this.partySize = 1,
    this.reset = false,
  });

  final String text;
  final ChefFoodContext preferences;
  final bool asksForMeals;
  final bool more;
  final ChefMenuReply? immediate;
  final int partySize;
  final bool reset;

  ChefFoodRequest forParty(int size) => ChefFoodRequest(
    text: text,
    preferences: preferences,
    asksForMeals: true,
    more: more,
    partySize: size,
  );

  ChefFoodRequest forAlternatives(ChefFoodContext context) => ChefFoodRequest(
    text: '',
    preferences: context,
    asksForMeals: true,
    more: true,
    partySize: partySize,
  );
}

/// Matches the current menu in memory. The UI can consume the same reply shape
/// from a different provider without giving that provider access to the cart.
class ChefMenuAssistant {
  const ChefMenuAssistant();

  static bool browsesMenu(String request) => _has(
    normalizeInput(request),
    'show menu categories|show (?:me )?the menu|عرض المنيو|وريني المنيو',
  );

  bool hasBudgetAmount(String request) {
    final query = normalizeInput(request);
    return _beforeAmount.hasMatch(query) ||
        _afterAmount.hasMatch(query) ||
        _justAmount.hasMatch(query);
  }

  static const _categories = <MealCategory, String>{
    MealCategory.burgers: 'burgers?|(?:ال)?(?:برجر|بيرجر|برغر|همبرجر)',
    MealCategory.drinks:
        'drinks?|beverages?|coffee|tea|soda|(?:ال)?مشروبات|قهوة|شاي',
    MealCategory.juices: 'juices?|(?:ال)?عصير|(?:ال)?عصاير|(?:ال)?عصائر',
    MealCategory.pizza: 'pizzas?|(?:ال)?بيتزا|(?:ال)?بيتسه',
    MealCategory.grills: 'grills?|grilled|(?:ال)?مشويات|مشوي',
    MealCategory.sandwiches:
        'sandwich(?:es)?|(?:ال)?ساندوتشات?|(?:ال)?سندوتشات?',
    MealCategory.mainCourse: 'main course|(?:ال)?وجبات الرئيسية|طبق رئيسي',
    MealCategory.starters: 'starters?|appetizers?|(?:ال)?مقبلات',
    MealCategory.salads: 'salads?|(?:ال)?سلطة|(?:ال)?سلطات',
    MealCategory.desserts: 'desserts?|(?:ال)?حلويات|(?:ال)?حلوى',
  };
  static const _ingredients = {
    'onion': 'onions?|(?:ال)?بصل',
    'garlic': 'garlic|(?:ال)?ثوم|(?:ال)?توم',
    'cheese': 'cheese|(?:ال)?جبنة|(?:ال)?جبن',
    'nuts': 'nuts?|peanuts?|(?:ال)?مكسرات|(?:ال)?فول سوداني',
    'chicken': 'chicken|(?:ال)?دجاج|(?:ال)?فراخ',
    'beef': 'beef|(?:ال)?لحم|(?:ال)?لحمة',
    'fish': 'fish|(?:ال)?سمك',
    'mushroom': 'mushrooms?|(?:ال)?مشروم|(?:ال)?فطر',
    'chocolate': 'chocolate|(?:ال)?شوكولاتة|(?:ال)?شوكولاته',
    'orange': 'oranges?|(?:ال)?برتقال',
  };
  static const _spicy =
      'spicy|hot sauce|chilli|chili|(?:ال)?(?:حار|حارة|حراق|حراقة|حراقه|شطة|شطه)|سبايسي';
  static const _light = 'light|خفيف|خفيفة';
  static const _cheap =
      'cheap|cheaper|affordable|cheapest|lowest price|رخيص|رخيصة|اقتصادي|اوفر|ارخص';
  static const _avoid =
      "no|without|avoid|don.t like|don't want|allergic to|من غير|بدون|بلاش|مش بحب|مبحبش|مش عايز|مش عايزة|مفيش|مفهوش";
  static const _budgetCue =
      'budget(?: of)?|under|within|up to|at most|max(?:imum)?|less than|ميزاني(?:تي|ة)|معايا|معي|اقل من|في حدود|حد اقصي|لحد|علي قد فلوسي';
  static const _currency =
      'egp|usd|pounds?|dollars?|جنيه(?:ات)?|جنية|دولار|ج\\s*\\.\\s*م';
  static const _amount =
      r'[+-]?(?:[0-9]{1,3}(?:,[0-9]{3})+|[0-9]+)(?:[.,][0-9]+)?';
  static final _beforeAmount = RegExp(
    '(?:$_budgetCue)'
    r'\s*(?:is\s+)?[:=]?\s*\$?\s*'
    '($_amount)'
    r'(?![0-9]|[.,][0-9])',
  );
  static final _afterAmount = RegExp(
    '($_amount)'
    r'\s*'
    '(?:$_currency)|'
    r'\$\s*'
    '($_amount)',
  );
  static final _justAmount = RegExp(
    '^($_amount)'
    r'[.!؟?]?$',
  );

  static const _reset =
      'i changed my mind|changed my mind|start over|clear my preferences|forget my preferences|غيرت رايي|غير رايي|ابدا من جديد|ابدأ من جديد|امسح تفضيلاتي';
  static const _clearBudget =
      'no budget|no price limit|ignore (?:the |my )?budget|forget (?:the |my )?budget|من غير ميزانية|من غير ميزانيه|شيل الميزانية|شيل الميزانيه|الغي الميزانية|ميزانية مفتوحة';
  static const _more =
      'more options|show me more|what else|anything else|something else|(?:show )?alternatives|حاجة تانية|حاجه تانيه|اختيارات تانية|وريني غيرهم|ايه كمان|هات غير(?:ه|ها|هم)|مش (?:ده|دي|دول|عاجبني)|غير دول|بدلهم';

  static String normalizeInput(String value) => _normalize(value);

  ChefFoodRequest prepare(
    String request, [
    ChefFoodContext previous = const ChefFoodContext(),
  ]) {
    var query = _normalize(request);
    final reset = _has(query, _reset);
    if (reset) {
      previous = const ChefFoodContext();
      query = query.replaceAll(RegExp('(?:$_reset)'), '').trim();
    }
    final clearBudget = _has(query, _clearBudget);
    if (clearBudget) {
      query = query.replaceAll(RegExp('(?:$_clearBudget)'), '').trim();
    }
    final cue = _has(query, _budgetCue);
    final currency = _has(query, _currency) || query.contains(r'$');
    final after = _afterAmount.firstMatch(query);
    final amount =
        _beforeAmount.firstMatch(query)?.group(1) ??
        after?.group(1) ??
        after?.group(2) ??
        _justAmount.firstMatch(query)?.group(1);
    final budget = amount == null ? null : _parseAmount(amount);
    ChefFoodRequest immediate(
      ChefMenuReply reply, [
      ChefFoodContext? context,
    ]) => ChefFoodRequest(
      text: query,
      preferences: context ?? previous,
      immediate: reply,
      reset: reset,
    );
    if ((cue || currency || amount != null) &&
        (budget == null || !budget.isFinite || budget <= 0)) {
      return immediate(
        const ChefMenuReply(
          'What budget should I use? Enter a number greater than zero.',
        ),
      );
    }
    if (_has(
      query,
      'allergies|allergy|allergic|allergens?|حساسية|عندي حساسيه',
    )) {
      return immediate(
        const ChefMenuReply(
          'The menu cannot confirm allergens or cross-contact. Please check with the restaurant before ordering.',
        ),
      );
    }

    final categories = <MealCategory>{};
    for (final entry in _categories.entries) {
      if (_has(query, entry.value)) categories.add(entry.key);
    }
    if (categories.contains(MealCategory.drinks)) {
      categories.add(MealCategory.juices);
    }

    final excluded = {...previous.excluded};
    final wanted = {...previous.wanted};
    final allIngredients = _ingredients.values
        .map((value) => '(?:$value)')
        .join('|');
    var ingredientChanged = false;
    for (final entry in _ingredients.entries) {
      final (key, ingredient) = (entry.key, entry.value);
      if (!_has(query, ingredient)) continue;
      ingredientChanged = true;
      if (_has(
        query,
        '(?:$_avoid)\\s+(?:(?:any|the|raw)\\s+)?'
        '(?:(?:$allIngredients)\\s*(?:,|،|and|or|و)\\s*)*(?:$ingredient)',
      )) {
        excluded.add(key);
        wanted.remove(key);
      } else if (_has(
        query,
        '(?:$ingredient)\\s+(?:is fine|are fine|is okay|are okay|عادي)',
      )) {
        excluded.remove(key);
        wanted.remove(key);
      } else if (_has(
            query,
            '(?:with|include|extra|ب|مع)\\s+(?:$ingredient)',
          ) ||
          !excluded.contains(key)) {
        excluded.remove(key);
        wanted.add(key);
      }
    }
    final mild = _has(
      query,
      '(?:$_avoid|not)\\s+(?:$_spicy)|mild|خفيف الشطة|من غير شطة',
    );
    final spicy = !mild && _has(query, _spicy);
    final filling = _has(
      query,
      'filling|hearty|تشبع|وجبة كبيرة|مش خفيف|مش خفيفة',
    );
    final light = !filling && _has(query, _light);
    final cheap = _has(query, _cheap);
    final more = _has(query, _more);
    final generic = _has(
      query,
      'hungry|recommend(?:ations?)?|suggest|best|favorite|جعان|جوعان|جعانه|هموت من الجوع|رشح(?:لي|لى)?|ظبطلي|زبطلي|احلي|افضل|اكل ايه',
    );
    final preferences = ChefFoodContext(
      categories: categories.isEmpty
          ? previous.categories
          : Set.unmodifiable(categories),
      budget: budget ?? (clearBudget ? null : previous.budget),
      currencyCaution: budget != null
          ? currency
          : !clearBudget && previous.currencyCaution,
      wanted: Set.unmodifiable(wanted),
      excluded: Set.unmodifiable(excluded),
      spice: mild
          ? ChefSpicePreference.mild
          : (spicy ? ChefSpicePreference.spicy : previous.spice),
      light: light || !filling && previous.light,
      cheapest: cheap || previous.cheapest,
      lastRecommendedIds: previous.lastRecommendedIds,
      rejectedIds: more
          ? Set.unmodifiable({
              ...previous.rejectedIds,
              ...previous.lastRecommendedIds,
            })
          : previous.rejectedIds,
      displayedIds: previous.displayedIds,
      searchedCategories: previous.searchedCategories,
    );
    final foodTerms =
        categories.isNotEmpty ||
        ingredientChanged ||
        mild ||
        spicy ||
        light ||
        filling ||
        cheap;
    if (!foodTerms && !generic && !more) {
      final remainder = query
          .replaceAll(_beforeAmount, '')
          .replaceAll(_afterAmount, '')
          .replaceAll(_justAmount, '')
          .replaceAll(RegExp('(?:$_currency)|[.?!؟،,:]'), '')
          .trim();
      if (reset && remainder.isEmpty && budget == null) {
        return immediate(
          const ChefMenuReply('Fresh start! What are you craving?'),
          preferences,
        );
      }
      if (clearBudget &&
          remainder.isEmpty &&
          !preferences.hasFoodPreferences &&
          budget == null) {
        return immediate(
          const ChefMenuReply('Budget cleared. What would you like?'),
          preferences,
        );
      }
      if (budget != null &&
          !preferences.hasFoodPreferences &&
          RegExp(r'^(?:i have(?: a)?|my|for)?$').hasMatch(remainder)) {
        return immediate(
          ChefMenuReply(
            'Got your budget. What sounds good: burgers, pizza, or something else?',
            budget: preferences.budget,
            currencyCaution: preferences.currencyCaution,
          ),
          preferences,
        );
      }
    }
    return ChefFoodRequest(
      text: query,
      preferences: preferences,
      asksForMeals:
          foodTerms || generic || more || budget != null || clearBudget,
      more: more,
      reset: reset,
    );
  }

  ChefMenuReply recommend(
    String request,
    Iterable<MealModel> menu, {
    ChefFoodContext context = const ChefFoodContext(),
  }) => recommendPrepared(prepare(request, context), menu);

  ChefMenuReply recommendPrepared(
    ChefFoodRequest request,
    Iterable<MealModel> menu,
  ) {
    if (request.immediate case final reply?) return reply;
    final preferences = request.preferences;
    final query = request.text;
    if (browsesMenu(query)) {
      final categories = {
        for (final meal in menu)
          if (meal.id.isNotEmpty && meal.isAvailable) meal.category,
      };
      return ChefMenuReply(
        categories.isEmpty
            ? 'There are no meals available on the menu right now.'
            : 'Here are the menu categories I found. Which one sounds good?',
        menuCategories: MealCategory.values
            .where(categories.contains)
            .toList(growable: false),
        outcome: categories.isEmpty ? ChefMenuOutcome.empty : null,
      );
    }
    final groupBudget = preferences.budget;
    final budget = groupBudget == null ? null : groupBudget / request.partySize;
    final namedMeals = {
      for (final meal in menu)
        if (meal.name.trim().isNotEmpty &&
            _has(query, RegExp.escape(_normalize(meal.name))))
          meal.id,
    };
    if (!request.asksForMeals && namedMeals.isEmpty) {
      return const ChefMenuReply(
        'What sounds good today? Tell me a dish, a preference, or your budget.',
      );
    }

    final available = menu
        .where((meal) => meal.id.isNotEmpty && meal.isAvailable)
        .toList();
    if (available.isEmpty) {
      return const ChefMenuReply(
        'There are no meals available on the menu right now.',
        outcome: ChefMenuOutcome.empty,
      );
    }
    final matches = <({MealModel meal, double price, int relevance})>[];
    final spicy = preferences.spice == ChefSpicePreference.spicy;
    final avoidSpicy = preferences.spice == ChefSpicePreference.mild;
    var categoryMatch = false;
    var overBudget = false;
    var exhausted = false;
    for (final meal in available) {
      if (namedMeals.isNotEmpty && !namedMeals.contains(meal.id)) continue;
      if (namedMeals.isEmpty &&
          preferences.categories.isNotEmpty &&
          !preferences.categories.contains(meal.category)) {
        continue;
      }
      categoryMatch = true;
      final name = _normalize(meal.name);
      final description = _normalize(meal.description);
      final details = '$name $description';
      if (preferences.excluded.any(
        (ingredient) => _has(details, _ingredients[ingredient]!),
      )) {
        continue;
      }
      if (preferences.wanted.isNotEmpty &&
          !preferences.wanted.every(
            (ingredient) => _has(details, _ingredients[ingredient]!),
          )) {
        continue;
      }
      final spicyInDish = _describesSpicy(details);
      final spicyChoice = meal.customizationGroups.any(
        (group) => group.options.any(
          (option) => _describesSpicy(_normalize(option.name)),
        ),
      );
      if (spicy && !spicyInDish && !spicyChoice || avoidSpicy && spicyInDish) {
        continue;
      }
      if (preferences.light &&
          meal.category != MealCategory.salads &&
          !_has(details, _light)) {
        continue;
      }
      final price = minimumPrice(meal);
      if (!price.isFinite) continue;
      if (groupBudget != null &&
          exceedsBudget(price * request.partySize, groupBudget)) {
        overBudget = true;
        continue;
      }
      if (namedMeals.isEmpty &&
          (preferences.rejectedIds.contains(meal.id) ||
              request.more && preferences.displayedIds.contains(meal.id))) {
        exhausted = true;
        continue;
      }
      matches.add((
        meal: meal,
        price: price,
        relevance:
            preferences.wanted
                .where((ingredient) => _has(name, _ingredients[ingredient]!))
                .length +
            (spicyInDish && spicy ? 2 : 0),
      ));
    }
    matches.sort((a, b) {
      if (preferences.cheapest && a.price != b.price) {
        return a.price.compareTo(b.price);
      }
      final relevance = b.relevance.compareTo(a.relevance);
      if (relevance != 0) return relevance;
      final rating = _rating(b.meal).compareTo(_rating(a.meal));
      if (rating != 0) return rating;
      final reviews = b.meal.ratingCount.compareTo(a.meal.ratingCount);
      if (reviews != 0) return reviews;
      final price = a.price.compareTo(b.price);
      return price != 0 ? price : a.meal.id.compareTo(b.meal.id);
    });

    if (matches.isEmpty) {
      final outcome = !categoryMatch && preferences.categories.isNotEmpty
          ? ChefMenuOutcome.category
          : exhausted
          ? ChefMenuOutcome.exhausted
          : overBudget
          ? ChefMenuOutcome.budget
          : ChefMenuOutcome.preferences;
      return ChefMenuReply(
        switch (outcome) {
          ChefMenuOutcome.category =>
            'There are no available meals in that category.',
          ChefMenuOutcome.budget =>
            'I found matching meals, but none fit your total budget.',
          ChefMenuOutcome.exhausted =>
            'That’s all I found with those preferences. Want to try something different?',
          _ =>
            'I couldn’t find an available match. Want to try another preference or budget?',
        },
        outcome: outcome,
        budget: budget,
        currencyCaution: preferences.currencyCaution,
      );
    }
    return ChefMenuReply(
      budget != null
          ? 'These options fit your meal budget. Customizations and checkout charges can change the total.'
          : spicy
          ? 'These meals list spice in their description or available options.'
          : 'Here are a few picks from the menu.',
      meals: matches.take(3).map((match) => match.meal).toList(growable: false),
      budget: budget,
      ingredientCaution: preferences.excluded.isNotEmpty || avoidSpicy,
      currencyCaution: preferences.currencyCaution,
    );
  }

  static bool exceedsBudget(double price, double budget) =>
      price - budget > 1e-8;

  /// Uses the existing picker’s effective prices, including its legacy defaults.
  /// A required selection can make the minimum higher than the base price.
  static double minimumPrice(MealModel meal) {
    if (meal.price < 0 || !meal.price.isFinite) return double.infinity;
    var price = meal.price;
    for (final group in mealWithDefaultChoices(meal).customizationGroups) {
      final minimum = _requiredCount(group);
      final maximum = _maxCount(group);
      final adjustments = [
        for (final option in group.options)
          if (option.priceAdjustment.isFinite) option.priceAdjustment,
      ]..sort();
      if (minimum > maximum || adjustments.length < minimum) {
        return double.infinity;
      }
      for (var i = 0; i < maximum && i < adjustments.length; i++) {
        if (i >= minimum && adjustments[i] >= 0) break;
        price += adjustments[i];
      }
    }
    return price < 0 ? double.infinity : price;
  }

  static double? selectedPrice(MealModel meal, Map<String, String> selection) {
    var price = meal.price;
    final groups = mealWithDefaultChoices(meal).customizationGroups;
    final validKeys = {'Notes', for (final group in groups) group.name};
    if (selection.keys.any((key) => !validKeys.contains(key))) return null;
    for (final group in groups) {
      final values = (selection[group.name] ?? '')
          .split('|')
          .where((name) => name.isNotEmpty)
          .toSet();
      if (values.length < _requiredCount(group) ||
          values.length > _maxCount(group)) {
        return null;
      }
      final options = {
        for (final option in group.options) option.name: option.priceAdjustment,
      };
      for (final value in values) {
        final adjustment = options[value];
        if (adjustment == null) return null;
        price += adjustment;
      }
    }
    return price.isFinite && price >= 0 ? price : null;
  }

  static int _requiredCount(MealOptionGroup group) =>
      group.required && group.minSelections == 0 ? 1 : group.minSelections;
  static int _maxCount(MealOptionGroup group) =>
      group.selectionType == MealSelectionType.single && group.maxSelections > 1
      ? 1
      : group.maxSelections;
  static double _rating(MealModel meal) =>
      meal.ratingCount > 0 && meal.ratingAverage.isFinite
      ? meal.ratingAverage
      : 0;
  static bool _describesSpicy(String text) =>
      _has(text, _spicy) &&
      !_has(text, '(?:not|non|no|مش|غير|بدون)[-\\s]+(?:$_spicy)');
  static bool _has(String text, String words) => RegExp(
    r'(?:^|[^a-z0-9\u0621-\u064a])(?:و(?=[\u0621-\u064a]))?'
    '(?:$words)'
    r'(?=$|[^a-z0-9\u0621-\u064a])',
  ).hasMatch(text);

  static double? _parseAmount(String amount) {
    final lastComma = amount.lastIndexOf(',');
    if (!amount.contains('.') &&
        lastComma == amount.indexOf(',') &&
        lastComma >= 0 &&
        amount.length - lastComma - 1 <= 2) {
      return double.tryParse(amount.replaceAll(',', '.'));
    }
    return double.tryParse(amount.replaceAll(',', ''));
  }

  static String _normalize(String value) {
    const digits = '٠١٢٣٤٥٦٧٨٩۰۱۲۳۴۵۶۷۸۹';
    return value
        .toLowerCase()
        .replaceAll('’', "'")
        .replaceAll(RegExp('[أإآٱ]'), 'ا')
        .replaceAll('ى', 'ي')
        .replaceAll(RegExp('[\\u064b-\\u065fـ]'), '')
        .replaceAll('٫', '.')
        .replaceAll('٬', ',')
        .replaceAllMapped(
          RegExp('[$digits]'),
          (match) => (digits.indexOf(match[0]!) % 10).toString(),
        )
        .trim();
  }
}
