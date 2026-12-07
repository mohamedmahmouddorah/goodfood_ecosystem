import 'package:flutter_test/flutter_test.dart';
import 'package:goodfood_ecosystem/features/chef_bot/chef_menu_assistant.dart';
import 'package:goodfood_ecosystem/features/menu/data/models/meal_model.dart';

void main() {
  const assistant = ChefMenuAssistant();
  const budgetBurger = MealModel(
    id: 'budget_burger',
    name: 'Classic Burger',
    description: 'Lettuce and cheddar',
    category: MealCategory.burgers,
    price: 195,
    imageUrl: '',
    customizationConfigured: true,
    ratingAverage: 4.6,
    ratingCount: 15,
  );
  final expensive = budgetBurger.copyWith(id: 'other_burger', price: 240);
  final unavailable = budgetBurger.copyWith(
    id: 'off-menu',
    price: 150,
    isAvailable: false,
  );
  final onions = budgetBurger.copyWith(
    id: 'onion_burger',
    description: 'Grilled onions',
  );
  final salad = budgetBurger.copyWith(
    id: 'salad',
    category: MealCategory.salads,
    name: 'Garden Salad',
    price: 70,
  );
  final juice = budgetBurger.copyWith(
    id: 'juice',
    category: MealCategory.juices,
    name: 'Orange Juice',
  );
  final hot = budgetBurger.copyWith(id: 'hot', description: 'Spicy sauce');
  final menu = [
    budgetBurger,
    expensive,
    unavailable,
    onions,
    salad,
    juice,
    hot,
  ];

  test(
    'Egyptian mixed wording understands budget, exclusions and mild food',
    () {
      final reply = assistant.recommend(
        'معايا ٢٠٠، عايز burger مفيش بصل، مش بحب الحراق',
        menu,
      );
      expect(reply.budget, 200);
      expect(reply.meals, [budgetBurger]);
      expect(reply.ingredientCaution, isTrue);
      expect(
        assistant.recommend('عايز أكل على قد فلوسي', menu).message,
        startsWith('What budget'),
      );
    },
  );

  test(
    'alternative chains never recycle rejected IDs and retain the budget',
    () {
      final items = [
        for (var index = 1; index <= 7; index++)
          budgetBurger.copyWith(
            id: 'b-$index',
            name: 'Burger $index',
            price: 100 + index.toDouble(),
          ),
        expensive,
        unavailable,
      ];
      var plan = assistant.prepare('معايا ١٥٠ وعايز برجر');
      final shown = <String>{};
      for (final phrase in ['هات غيره', 'بدلهم', 'Anything else?']) {
        final reply = assistant.recommendPrepared(plan, items);
        expect(reply.meals.every((meal) => meal.price <= 150), isTrue);
        for (final meal in reply.meals) {
          expect(shown.add(meal.id), isTrue);
        }
        plan = assistant.prepare(
          phrase,
          plan.preferences.withRecommendations(
            reply.meals.map((meal) => meal.id),
          ),
        );
      }
      expect(shown, hasLength(7));
      expect(
        assistant.recommendPrepared(plan, items).message,
        startsWith('That’s all I found'),
      );
    },
  );

  test('budget memory and category changes constrain later Arabic turns', () {
    final budget = assistant.prepare('معايا ٢٠٠ جنيه.');
    expect(budget.immediate?.message, startsWith('Got your budget'));
    expect(budget.immediate?.meals, isEmpty);
    final burgers = assistant.prepare('عايز برجر', budget.preferences);
    final result = assistant.recommendPrepared(burgers, menu);
    expect(result.budget, 200);
    expect(
      result.meals.every((meal) => meal.category == MealCategory.burgers),
      isTrue,
    );
    expect(result.meals, isNot(contains(expensive)));
    final drinks = assistant.prepare('وريني المشروبات', burgers.preferences);
    expect(assistant.recommendPrepared(drinks, menu).meals, [juice]);
    final reset = assistant.prepare('غير رأيي', drinks.preferences);
    expect(reset.immediate?.message, startsWith('Fresh start'));
    expect(reset.preferences.budget, isNull);
    expect(reset.preferences.categories, isEmpty);
  });

  test(
    'cheaper and more refine the earlier menu set without losing preferences',
    () {
      final premiumSalad = salad.copyWith(
        id: 'premium-salad',
        name: 'Premium Salad',
        price: 90,
        ratingAverage: 4.9,
      );
      final light = assistant.prepare('Something light');
      final cheap = assistant.prepare('The cheapest one?', light.preferences);
      final matches = assistant.recommendPrepared(cheap, [
        ...menu,
        premiumSalad,
      ]);
      expect(matches.meals, [salad, premiumSalad]);
      final more = assistant.prepare(
        'What else?',
        cheap.preferences.withRecommendations([salad.id]),
      );
      expect(assistant.recommendPrepared(more, [...menu, premiumSalad]).meals, [
        premiumSalad,
      ]);
    },
  );

  test(
    'ingredient preferences can carry over and be cleared without making safety claims',
    () {
      final exclusion = assistant.prepare('مش عايز بصل');
      final burger = assistant.prepare('عايز برجر', exclusion.preferences);
      final reply = assistant.recommendPrepared(burger, menu);
      expect(reply.ingredientCaution, isTrue);
      expect(reply.meals, isNot(contains(onions)));
      final changed = assistant.prepare('Onions are fine', burger.preferences);
      expect(changed.preferences.excluded, isEmpty);
      expect(changed.preferences.wanted, isEmpty);
      final chained = assistant.prepare('Burgers without onions or garlic');
      expect(chained.preferences.excluded, {'onion', 'garlic'});
      expect(chained.preferences.wanted, isEmpty);
      final clearing = assistant.prepare(
        'no price limit',
        assistant.prepare('Budget 200, burgers').preferences,
      );
      expect(clearing.preferences.budget, isNull);
      expect(clearing.preferences.categories, {MealCategory.burgers});
    },
  );

  test(
    'Egyptian Arabic intent uses actual category, availability and budget',
    () {
      final reply = assistant.recommend('معايا ٢٠٠ جنيه وعايز برجر', menu);
      expect(reply.budget, 200);
      expect(
        reply.meals.map((meal) => meal.id),
        unorderedEquals(['budget_burger', 'onion_burger', 'hot']),
      );
      expect(reply.meals, everyElement(isIn(menu)));
      expect(reply.meals.map((meal) => meal.price), everyElement(195));
      expect(reply.currencyCaution, isTrue);
    },
  );

  test(
    'English recognizes budget, decimal limit, categories and no matches',
    () {
      final reply = assistant.recommend(
        'Show me burgers. My budget is 194.99.',
        menu,
      );
      expect(reply.budget, 194.99);
      expect(reply.meals, isEmpty);
      final matches = assistant.recommend('Show me drinks', menu);
      expect(matches.meals, [juice]);
      expect(assistant.recommend('وريني المشروبات', menu).meals, [juice]);
      expect(assistant.recommend('I have a budget of 200.', menu).budget, 200);
      expect(assistant.recommend('Under \$200', menu).budget, 200);
    },
  );

  test(
    'asks for intent or a positive budget and distinguishes an empty menu',
    () {
      expect(
        assistant.recommend('مرحبا', menu).message,
        startsWith('What sounds good'),
      );
      expect(
        assistant.recommend('Budget -10', menu).message,
        startsWith('What budget'),
      );
      expect(
        assistant.recommend('ميزانيتي صفر', menu).message,
        startsWith('What budget'),
      );
      expect(
        assistant.recommend('Show me burgers', [unavailable]).message,
        startsWith('There are no meals'),
      );
    },
  );

  test('uses cheap, light and spicy signals without inventing details', () {
    expect(
      assistant.recommend('Recommend a cheap meal', menu).meals.first,
      salad,
    );
    expect(assistant.recommend('عايز حاجة خفيفة', menu).meals, [salad]);
    expect(assistant.recommend('عايز حاجة حارة', menu).meals, [hot]);
    final exclusion = assistant.recommend(
      "I don't like onions. Show me burgers",
      menu,
    );
    expect(exclusion.meals, isNot(contains(onions)));
    expect(exclusion.ingredientCaution, isTrue);
    expect(assistant.recommend('مش بحب البصل', menu).ingredientCaution, isTrue);
    expect(assistant.recommend('I have an onion allergy', menu).meals, isEmpty);
  });

  test(
    'budget includes required menu option pricing and validates the selection',
    () {
      final configured = budgetBurger.copyWith(
        customizationGroups: const [
          MealOptionGroup(
            name: 'Patty',
            required: true,
            minSelections: 1,
            options: [
              MealOption(name: 'Single', priceAdjustment: 10),
              MealOption(name: 'Double', priceAdjustment: 30),
            ],
          ),
        ],
      );
      expect(
        assistant.recommend('Burger under 200', [configured]).meals,
        isEmpty,
      );
      expect(
        assistant.recommend('Burger under 205', [configured]).meals.single,
        same(configured),
      );
      expect(ChefMenuAssistant.minimumPrice(configured), 205);
      expect(ChefMenuAssistant.selectedPrice(configured, {}), isNull);
      expect(
        ChefMenuAssistant.selectedPrice(configured, {'Patty': 'Unknown'}),
        isNull,
      );
      expect(
        ChefMenuAssistant.selectedPrice(configured, {'Patty': 'Double'}),
        225,
      );
    },
  );
}
