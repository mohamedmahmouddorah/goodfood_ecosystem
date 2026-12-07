import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../../core/localization/goodfood_localizations.dart';
import 'chef_chat_cubit.dart';
import 'chef_guided_pick.dart';
import 'chef_menu_assistant.dart';
import 'chef_order_assistant.dart';

enum ChefQuickReply {
  guide('Pick my meal', 'Pick my meal'),
  food('Recommend food', 'Recommend food'),
  budget('I have a budget', 'Change my budget'),
  budget200('Budget: 200 EGP', 'Budget: 200 EGP'),
  track('Track my orders', 'Show my orders'),
  other('Show alternatives', 'Show alternatives'),
  cheapest('Cheapest option', 'Cheapest meal'),
  menu('Browse menu', 'Show menu categories'),
  status('Order status', 'What is my order status?'),
  details('Order details', 'Show my order details'),
  orders('My Orders', ''),
  largerBudget('Budget: 500 EGP', 'Budget: 500 EGP'),
  alone('Just me', '1 person'),
  two('Two people', '2 people'),
  three('Three people', '3 people'),
  choose('You choose', 'Choose for me'),
  filling('Something filling', 'Something filling'),
  anyFood('Any food', 'Any food'),
  widen('Try other categories', 'Try other categories'),
  raise('Raise the budget', 'Change my budget'),
  mealDetails('First meal details', ''),
  addMeal('Add first meal to cart', ''),
  retry('Retry menu', ''),
  burgers('Burgers', 'Burgers'),
  pizza('Pizza', 'Pizza');

  const ChefQuickReply(this.label, this.request);
  final String label;
  final String request;

  static List<ChefQuickReply> forChat(
    ChefGuidedStep? step,
    ChefChatTurn? turn, {
    required bool ordersAvailable,
    bool cartAvailable = false,
    bool categorySelected = false,
  }) => switch (turn?.reply?.outcome) {
    _ when turn?.orderQuery?.intent == ChefOrderIntent.cart => const [
      menu,
      food,
    ],
    _ when turn?.orderQuery != null =>
      ordersAvailable ? const [status, details, orders] : const [orders],
    ChefMenuOutcome.unavailable || ChefMenuOutcome.empty => const [retry],
    _ when step == ChefGuidedStep.budget => const [budget200, largerBudget],
    _ when step == ChefGuidedStep.people => const [alone, two, three],
    _ when step == ChefGuidedStep.preference => const [
      choose,
      burgers,
      pizza,
      filling,
      anyFood,
    ],
    _ when turn?.reply?.meals.isNotEmpty ?? false => [
      other,
      mealDetails,
      if (cartAvailable) addMeal,
      cheapest,
    ],
    _ when turn?.reply?.outcome != null => const [widen, raise, menu],
    _
        when categorySelected ||
            (turn?.reply?.menuCategories.isNotEmpty ?? false) =>
      const [other, cheapest, widen, menu],
    _ => const [guide, food, budget, track],
  };
}

class ChefQuickReplies extends StatelessWidget {
  const ChefQuickReplies({super.key, required this.replies, this.onTap});

  final List<ChefQuickReply> replies;
  final ValueChanged<ChefQuickReply>? onTap;

  @override
  Widget build(BuildContext context) {
    final behavior = ScrollConfiguration.of(context);
    return ScrollConfiguration(
      behavior: behavior.copyWith(
        dragDevices: {...behavior.dragDevices, PointerDeviceKind.mouse},
      ),
      child: SingleChildScrollView(
        key: ValueKey('suggestions-${replies.first.name}'),
        scrollDirection: Axis.horizontal,
        primary: false,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Row(
          spacing: 7,
          children: [
            for (final reply in replies)
              ActionChip(
                key: ValueKey(reply),
                label: AppText(reply.label),
                materialTapTargetSize: MaterialTapTargetSize.padded,
                onPressed: onTap == null ? null : () => onTap!(reply),
              ),
          ],
        ),
      ),
    );
  }
}
