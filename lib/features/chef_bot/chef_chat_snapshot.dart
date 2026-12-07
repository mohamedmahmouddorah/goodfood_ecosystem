import '../menu/data/models/meal_model.dart';
import 'chef_chat_cubit.dart';
import 'chef_food_context.dart';
import 'chef_menu_assistant.dart';

Map<String, Object?> encodeChefTurn(ChefChatTurn turn) {
  final reply = turn.reply;
  final plan = turn.foodRequest;
  return {
    'request': turn.request,
    'cached': turn.cached,
    'retry': turn.canRetry,
    'categoryOutcome': turn.categoryOutcome?.name,
    if (plan != null)
      'plan': {
        'text': plan.text,
        'preferences': plan.preferences.toJson(),
        'asks': plan.asksForMeals,
        'more': plan.more,
        'party': plan.partySize,
      },
    if (reply != null)
      'reply': {
        'message': reply.message,
        'budget': reply.budget,
        'ingredient': reply.ingredientCaution,
        'currency': reply.currencyCaution,
        'outcome': reply.outcome?.name,
        'categories': reply.menuCategories.map((item) => item.name).toList(),
        'meals': [
          for (final meal in reply.meals)
            {
              ...meal.toMap(),
              'id': meal.id,
              'ratingAverage': meal.ratingAverage,
              'ratingCount': meal.ratingCount,
              'localImagePath': meal.localImagePath,
              'localImageName': meal.localImageName,
            },
        ],
      },
  };
}

ChefChatTurn decodeChefTurn(Map<String, dynamic> data) {
  final reply = data['reply'] as Map<String, dynamic>?;
  final plan = data['plan'] as Map<String, dynamic>?;
  return ChefChatTurn(
    data['request'] as String,
    cached: data['cached'] as bool,
    canRetry: data['retry'] as bool,
    categoryOutcome: data['categoryOutcome'] == null
        ? null
        : ChefMenuOutcome.values.byName(data['categoryOutcome'] as String),
    foodRequest: plan == null
        ? null
        : ChefFoodRequest(
            text: plan['text'] as String,
            preferences: ChefFoodContext.fromJson(plan['preferences']),
            asksForMeals: plan['asks'] as bool,
            more: plan['more'] as bool,
            partySize: plan['party'] as int,
          ),
    reply: reply == null
        ? null
        : ChefMenuReply(
            reply['message'] as String,
            budget: (reply['budget'] as num?)?.toDouble(),
            ingredientCaution: reply['ingredient'] as bool,
            currencyCaution: reply['currency'] as bool,
            outcome: reply['outcome'] == null
                ? null
                : ChefMenuOutcome.values.byName(reply['outcome'] as String),
            menuCategories: (reply['categories'] as List)
                .cast<String>()
                .map(MealCategory.values.byName)
                .toList(),
            meals: (reply['meals'] as List)
                .cast<Map<String, dynamic>>()
                .map(_decodeMeal)
                .toList(),
          ),
  );
}

MealModel _decodeMeal(Map<String, dynamic> data) => MealModel(
  id: data['id'] as String,
  name: data['name'] as String,
  category: MealCategory.fromKey(data['category'] as String),
  price: (data['price'] as num).toDouble(),
  imageUrl: data['imageUrl'] as String,
  description: data['description'] as String,
  isAvailable: data['isAvailable'] as bool,
  localImagePath: data['localImagePath'] as String?,
  localImageName: data['localImageName'] as String?,
  ratingAverage: (data['ratingAverage'] as num).toDouble(),
  ratingCount: data['ratingCount'] as int,
  customizationConfigured: data['customizationConfigured'] as bool,
  customizationGroups: (data['customizationGroups'] as List)
      .cast<Map<String, dynamic>>()
      .map(MealOptionGroup.fromMap)
      .toList(),
);
