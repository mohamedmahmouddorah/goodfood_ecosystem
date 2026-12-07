import '../customer_order_management/data/models/order_model.dart';

enum ChefOrderIntent {
  status,
  details,
  total,
  notes,
  history,
  latest,
  eta,
  readOnly,
  cart,
}

class ChefOrderQuery {
  const ChefOrderQuery(this.intent, {this.reference, this.selectedId});

  final ChefOrderIntent intent;
  final String? reference;
  final String? selectedId;
  bool get needsOrders =>
      intent != ChefOrderIntent.cart && intent != ChefOrderIntent.readOnly;

  static ChefOrderQuery? parse(String input, {String? selectedId}) {
    final text = _normalize(input);
    bool has(String pattern) => RegExp(
      r'(?:^|[^a-z0-9\u0621-\u064a])(?:و(?=[\u0621-\u064a]))?'
      '(?:$pattern)'
      r'(?=$|[^a-z0-9\u0621-\u064a])',
    ).hasMatch(text);
    final reference = RegExp(
      r'#\s*([a-z0-9][a-z0-9_-]*)|(?:^order|(?:my|the|track|show|where is) order|order (?:number|id)|(?:ال)?اوردر|(?:ال)?طلب)\s+(?:رقم\s+)?(\d+[a-z0-9_-]*)',
    ).firstMatch(text);
    final id = reference?.group(1) ?? reference?.group(2);
    final order =
        id != null ||
        has(
          'my orders?|my food|my meal|the order|order status|order details|orders history|'
          'what did i order|what notes did i leave|'
          '(?:ال)?اوردر(?:ات|اتي)?|طلبي|طلباتي|(?:ال)?طلب(?:ات)?|طلبت ايه|الشيف (?:بدا|خلص)|ملاحظات ايه',
        );
    final total = has('how much|total|cost|بكام|اجمالي|كان بكام|حسابه كام|كام');
    final notes = has('notes?|ملاحظات|ملاحظه|ملاحظة');
    final eta = has(
      'eta|how long|when will|when is|how soon|بعد قد ايه|هيوصل امتي|هيوصل امتى|فاضل قد ايه|هيجهز امتي',
    );
    final history = has(
      'my orders|order history|show orders|طلباتي|طلباتي كلها|الاوردرات|اوردراتي',
    );
    final latest = has(
      'latest|last order|recent order|اخر (?:ال)?اوردر|اخر (?:ال)?طلب(?:ته)?',
    );
    final details = has(
      'details|what did i order|what i ordered|طلبت ايه|تفاصيل',
    );
    final mutation = has(
      'cancel (?:my |the |this )?order|confirm delivery|mark (?:my |the )?order|'
      'place (?:my |the |this )?order|submit feedback|rate (?:my |the )?order|'
      'الغي (?:لي )?(?:ال)?(?:اوردر|طلب)|الغي طلبي|الغاء (?:ال)?طلب|اكد الاستلام|'
      'عدل الطلب|غير الطلب|قيم الطلب|اعمل نفس الطلب|اطلب تاني',
    );
    if (mutation ||
        selectedId != null &&
            has('cancel it|rate it|الغيه|الغي ده|اكد استلامه')) {
      return const ChefOrderQuery(ChefOrderIntent.readOnly);
    }
    if (has('cart|basket|السلة|السله') && !order) {
      return const ChefOrderQuery(ChefOrderIntent.cart);
    }
    final shortFollowUp = RegExp(
      r'^(?:(?:and |so )?how much(?: was it)?|(?:and )?the notes|is it ready|has it been delivered|'
      r'(?:طب )?(?:كان بكام|بكام|جاهز ولا لسه|هو جهز|الملاحظات ايه))[?؟.!]*$',
    ).hasMatch(text);
    if (!order &&
        !latest &&
        !history &&
        !(selectedId != null && shortFollowUp)) {
      return null;
    }
    final intent = switch ((history, latest, eta, notes, total, details)) {
      (true, _, _, _, _, _) when id == null => ChefOrderIntent.history,
      (_, true, _, _, _, _) when id == null => ChefOrderIntent.latest,
      (_, _, true, _, _, _) => ChefOrderIntent.eta,
      (_, _, _, true, _, _) => ChefOrderIntent.notes,
      (_, _, _, _, true, _) => ChefOrderIntent.total,
      (_, _, _, _, _, true) => ChefOrderIntent.details,
      _ => ChefOrderIntent.status,
    };
    return ChefOrderQuery(intent, reference: id, selectedId: selectedId);
  }

  static String _normalize(String text) {
    const digits = '٠١٢٣٤٥٦٧٨٩۰۱۲۳۴۵۶۷۸۹';
    return text
        .toLowerCase()
        .replaceAll(RegExp('[أإآٱ]'), 'ا')
        .replaceAll('ى', 'ي')
        .replaceAll(RegExp('[\u064b-\u065fـ]'), '')
        .replaceAllMapped(
          RegExp('[$digits]'),
          (match) => (digits.indexOf(match[0]!) % 10).toString(),
        )
        .trim();
  }
}

class ChefOrderResult {
  const ChefOrderResult(
    this.message, {
    this.orders = const [],
    this.choose = false,
  });

  final String message;
  final List<OrderModel> orders;
  final bool choose;

  static ChefOrderResult resolve(
    ChefOrderQuery query,
    List<OrderModel> orders, {
    String? pinnedId,
  }) {
    if (orders.isEmpty) {
      return const ChefOrderResult(
        'No orders are available for this customer session. You can check My Orders.',
      );
    }
    if (query.intent == ChefOrderIntent.history) {
      return ChefOrderResult(
        'Here are up to three of your orders.',
        orders: orders.take(3).toList(),
      );
    }
    if (query.intent == ChefOrderIntent.latest &&
        query.reference == null &&
        pinnedId == null) {
      final latest = orders.first;
      if (hasOrderDate(latest) &&
          (orders.length == 1 ||
              orders.every((order) => hasOrderDate(order)) &&
                  latest.createdAt.isAfter(orders[1].createdAt))) {
        return ChefOrderResult(
          'Here’s your latest available order.',
          orders: [latest],
        );
      }
      return ChefOrderResult(
        'I can’t tell which order is newest from the saved dates. Which one do you mean?',
        orders: orders.take(3).toList(),
        choose: true,
      );
    }

    final reference = query.reference;
    List<OrderModel> matches;
    if (pinnedId != null) {
      matches = orders.where((order) => order.docId == pinnedId).toList();
    } else if (reference != null) {
      matches = orders
          .where(
            (order) =>
                order.docId.toLowerCase() == reference ||
                orderDisplayId(order).toLowerCase() == reference,
          )
          .toList();
    } else if (query.selectedId != null) {
      matches = orders
          .where((order) => order.docId == query.selectedId)
          .toList();
    } else {
      final active = orders
          .where(
            (order) =>
                order.status != OrderStatus.delivered &&
                order.status != OrderStatus.canceled,
          )
          .toList();
      matches =
          query.intent == ChefOrderIntent.status ||
              query.intent == ChefOrderIntent.eta
          ? (active.isEmpty ? orders : active)
          : orders;
    }
    if (matches.isEmpty) {
      return const ChefOrderResult(
        'I couldn’t find that order in your available orders.',
      );
    }
    if (matches.length > 1) {
      return ChefOrderResult(
        'I found more than one order. Which one do you mean?',
        orders: matches.take(3).toList(),
        choose: true,
      );
    }
    final order = matches.single;
    final message = switch (query.intent) {
      ChefOrderIntent.eta =>
        'I don’t have a confirmed prep or delivery time, but here’s the current order status.',
      ChefOrderIntent.notes => 'Here are the notes saved with your order.',
      ChefOrderIntent.total => 'Here’s the total recorded on your order.',
      ChefOrderIntent.details => 'Here’s what you ordered.',
      ChefOrderIntent.latest => 'Here’s your latest available order.',
      _ => switch (order.status) {
        OrderStatus.pending =>
          'Your order is in and is still waiting to be prepared.',
        OrderStatus.preparing => 'The kitchen is working on your order.',
        OrderStatus.ready => 'Good news! Your order is marked ready.',
        OrderStatus.delivered => 'Enjoy! Your order is marked delivered.',
        OrderStatus.canceled => 'Your order is marked cancelled.',
      },
    };
    return ChefOrderResult(message, orders: [order]);
  }
}

bool hasOrderDate(OrderModel order) =>
    order.createdAt.millisecondsSinceEpoch > 0;

String orderDisplayId(OrderModel order) {
  final saved = order.dispId.trim();
  if (saved.isNotEmpty) {
    return saved.startsWith('#') ? saved.substring(1) : saved;
  }
  final id = order.docId;
  return id.length > 8 ? id.substring(id.length - 8) : id;
}
