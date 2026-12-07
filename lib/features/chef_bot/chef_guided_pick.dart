import 'chef_menu_assistant.dart';

enum ChefGuidedStep { budget, people, preference }

class ChefGuidedPick {
  static final _start = RegExp(
    r'^(?:(?:فجله|fagla)[ ,،]+)?(?:[ظز]بطني|pick my meal)(?:[ ,،]+(?:يا )?(?:فجله|fagla))?[!؟?.]*$',
  );
  static final _choose = RegExp(
    r'^(?:choose for me|you choose|surprise me|any food|try other categories|widen the choices|اختار انت|اختارلي|اي اكل|اي حاجة|اي حاجه|جرب انواع اكل تانيه|وسع الاختيارات|على ذوقك|علي ذوقك)[!؟?.]*$',
  );
  static const _words = {
    'one': 1,
    'two': 2,
    'three': 3,
    'four': 4,
    'five': 5,
    'six': 6,
    'واحد': 1,
    'لوحدي': 1,
    'اتنين': 2,
    'اثنين': 2,
    'تنين': 2,
    'تلاته': 3,
    'تلاتة': 3,
    'ثلاثة': 3,
    'اربعه': 4,
    'اربعة': 4,
    'خمسه': 5,
    'خمسة': 5,
    'سته': 6,
    'ستة': 6,
  };
  static final _count = '(?:[0-9]+|${_words.keys.join('|')})';
  static final _party = RegExp(
    r'(?:\bfor |(?:^|[^\u0621-\u064a])و?احنا\s+|(?:يكفي|لعدد|عددنا)\s+|\bwe(?: are|.re)\s+)'
    '($_count)'
    r'(?=$|[^a-z0-9\u0621-\u064a])|'
    '($_count)'
    r'\s+(?:people|persons?|guests?|افراد|اشخاص|شخص|ناس)(?=$|[^a-z0-9\u0621-\u064a])',
  );
  static final _bare = RegExp(
    '^($_count)'
    r'[.!؟?]*$',
  );
  static final _combinedBudget = RegExp(
    r'^([0-9]+(?:[.,][0-9]+)?)\s+(?:and\b|و)',
  );

  static bool starts(String text) =>
      _start.hasMatch(ChefMenuAssistant.normalizeInput(text));
  static bool chooses(String text) =>
      _choose.hasMatch(ChefMenuAssistant.normalizeInput(text));
  static bool confirms(String text) =>
      const {'yes', 'اه', 'ايوه', 'ايوا', 'تمام'}.contains(
        ChefMenuAssistant.normalizeInput(
          text,
        ).replaceAll(RegExp(r'[!؟?.]'), ''),
      );
  static bool declines(String text) => const {'no', 'لا', 'لأ', 'لاء'}.contains(
    ChefMenuAssistant.normalizeInput(text).replaceAll(RegExp(r'[!؟?.]'), ''),
  );
  static bool isBareCount(String text) =>
      _bare.hasMatch(ChefMenuAssistant.normalizeInput(text));

  static int? people(String text, {bool allowBare = false}) {
    final normalized = ChefMenuAssistant.normalizeInput(text);
    final match = _party.firstMatch(normalized);
    final word =
        match?.group(1) ??
        match?.group(2) ??
        (allowBare ? _bare.firstMatch(normalized)?.group(1) : null);
    final count = word == null ? null : _words[word] ?? int.tryParse(word);
    return count != null && count > 0 ? count : null;
  }

  static String budgetInput(String text) =>
      _combinedBudget.hasMatch(ChefMenuAssistant.normalizeInput(text))
      ? 'Budget $text'
      : text;
}
