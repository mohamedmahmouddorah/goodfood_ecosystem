/// Rotate only introductory copy. Prices, statuses and error explanations
/// remain attached to the verified result.
class ChefVoice {
  final _uses = <String, int>{};

  void reset() => _uses.clear();

  static const _variants = {
    'Here are a few picks from the menu.': [
      'Here are a few picks from the menu.',
      'I’d start with these picks from the menu.',
      'These caught my eye on the menu.',
    ],
    'These options fit your meal budget. Customizations and checkout charges can change the total.': [
      'These options fit your meal budget. Customizations and checkout charges can change the total.',
      'I found these within your meal budget. Extras and checkout fees may change what you pay.',
    ],
    'Here are some different options from the menu.': [
      'Here are some different options from the menu.',
      'Let’s try another round of picks.',
    ],
    'What sounds good today? Tell me a dish, a preference, or your budget.': [
      'What sounds good today? Tell me a dish, a preference, or your budget.',
      'Give me a starting point: something light, a type of food, or a budget.',
    ],
    'There are no new matches. Try another category or change your budget.': [
      'There are no new matches. Try another category or change your budget.',
      'I’ve run out of picks with those filters. Want to browse the menu or adjust your budget?',
    ],
    'What are you in the mood for?': [
      'What are you in the mood for?',
      'Hungry? Let’s fix that. Something light or a full meal?',
    ],
  };

  String line(String message) {
    final choices = _variants[message];
    if (choices == null) return message;
    final index = _uses.update(
      message,
      (count) => count + 1,
      ifAbsent: () => 0,
    );
    return choices[index % choices.length];
  }
}
