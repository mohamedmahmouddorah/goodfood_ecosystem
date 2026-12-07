import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart' show Firebase;
// The FlutterFire platform package supplies the test-only native channel mock.
// ignore: depend_on_referenced_packages
import 'package:firebase_core_platform_interface/test.dart';
import 'package:flutter/services.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:goodfood_ecosystem/core/localization/goodfood_localizations.dart';
import 'package:goodfood_ecosystem/core/theme/app_theme.dart';
import 'package:goodfood_ecosystem/features/chef_bot/chef_bot_overlay.dart';
import 'package:goodfood_ecosystem/features/chef_bot/chef_chat_cubit.dart';
import 'package:goodfood_ecosystem/features/chef_bot/chef_chat_screen.dart';
import 'package:goodfood_ecosystem/features/chef_bot/chef_food_context.dart';
import 'package:goodfood_ecosystem/features/chef_bot/chef_guided_pick.dart';
import 'package:goodfood_ecosystem/features/chef_bot/chef_menu_assistant.dart';
import 'package:goodfood_ecosystem/features/chef_bot/chef_order_card.dart';
import 'package:goodfood_ecosystem/features/chef_bot/chef_order_progress.dart';
import 'package:goodfood_ecosystem/features/chef_bot/chef_quick_replies.dart';
import 'package:goodfood_ecosystem/features/chef_bot/chef_robot_avatar.dart';
import 'package:goodfood_ecosystem/features/chef_bot/chef_steam.dart';
import 'package:goodfood_ecosystem/features/chef_bot/chef_session_cache.dart';
import 'package:goodfood_ecosystem/features/customer_order_management/data/models/order_item_model.dart';
import 'package:goodfood_ecosystem/features/customer_order_management/data/models/order_model.dart';
import 'package:goodfood_ecosystem/features/customer_order_management/data/repositry/cart_repo.dart';
import 'package:goodfood_ecosystem/features/customer_order_management/presentation/view_model/cart_cubit.dart';
import 'package:goodfood_ecosystem/features/menu/data/models/meal_model.dart';
import 'package:goodfood_ecosystem/features/menu/data/repositories/menu_repository.dart';
import 'package:goodfood_ecosystem/features/menu/data/services/menu_remote_service.dart';
import 'package:goodfood_ecosystem/features/menu/presentation/view/meal_details_screen.dart';
import 'package:goodfood_ecosystem/features/orders/presentation/view/customer_order_details_screen.dart';
import 'package:goodfood_ecosystem/features/orders/presentation/view_models/orders_cubit.dart';

class _Menu extends Fake implements MenuRepository {
  _Menu(this.watch);
  final Stream<RemoteMealsSnapshot> Function() watch;
  @override
  Stream<RemoteMealsSnapshot> watchAvailableMeals() => watch();
  @override
  Future<List<MealModel>?> readAvailableMealsFromCache() async => null;
}

class _Cart extends Fake implements CartRepo {
  final items = <String, OrderItemModel>{};
  bool shouldFail = false;

  @override
  OrderItemModel? searchItem(String key) => items[key];

  @override
  Future<OrderItemModel> addtoCart(OrderItemModel item) async {
    if (shouldFail) throw StateError('Cart unavailable');
    final stored = items[item.cartKey];
    if (stored != null) {
      stored.quantity++;
      return stored;
    }
    return items[item.cartKey] = item;
  }
}

class _Ranker implements ChefRecommendationProvider {
  _Ranker(this.response);

  final List<String> Function(List<String>) response;
  List<String>? candidates;

  @override
  Future<List<String>> rank({
    required List<String> candidateIds,
    required ChefFoodContext preferences,
  }) async {
    candidates = candidateIds;
    return response(candidateIds);
  }
}

const _burger = MealModel(
  id: 'menu-burger-7',
  name: 'Garden Burger',
  category: MealCategory.burgers,
  price: 110,
  imageUrl: '',
  description: 'Griddled patty and lettuce',
  customizationConfigured: true,
  ratingAverage: 4.5,
  ratingCount: 12,
);

OrderModel _customerOrder(String id, OrderStatus status, {int date = 2}) =>
    OrderModel(
      docId: 'authorized-$id',
      dispId: id,
      tableNo: 7,
      noOfGuests: 1,
      customerId: 'customer-1',
      clientName: 'Private name',
      notes: 'Sauce on the side',
      meals: [
        OrderItemModel(
          mealId: _burger.id,
          mealName: _burger.name,
          mealImage: '',
          quantity: 2,
          unitPrice: 90,
          selectedOptions: const {'Notes': 'No onions'},
        ),
      ],
      status: status,
      subtotal: 180,
      serviceCharge: 18,
      total: 198,
      createdAt: DateTime(2026, 2, date),
    );

Stream<RemoteMealsSnapshot> _menuWith(
  List<MealModel> meals, {
  bool cached = false,
}) => Stream.value(
  RemoteMealsSnapshot(
    meals: meals,
    isFromCache: cached,
    hasPendingWrites: false,
  ),
);

const _customerRoutes = [
  '/customer_details',
  '/menu',
  '/cart',
  '/checkout',
  '/order_confirmed',
  '/orders',
  '/customer_profile',
];

Finder get _robot => find.byType(ChefRobotAvatar);
Finder get _chat => find.byType(ChefChatScreen);

Future<NavigatorState> _mount(
  WidgetTester tester, {
  String initialRoute = '/menu',
  bool dark = false,
  bool reduceMotion = false,
  Locale locale = const Locale('en'),
  MenuRepository? repository,
  CartCubit? cart,
  OrdersLoader? loadOrders,
  ChefSessionCache? sessionCache,
}) async {
  final key = GlobalKey<NavigatorState>();
  final routes = ChefBotRouteObserver();
  addTearDown(routes.dispose);
  tester.view.physicalSize = const Size(390, 820);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      navigatorKey: key,
      navigatorObservers: [routes],
      initialRoute: initialRoute,
      locale: locale,
      supportedLocales: GoodFoodLocalizations.supportedLocales,
      localizationsDelegates: const [
        GoodFoodLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      theme: AppTheme.light('Arimo'),
      darkTheme: ThemeData.dark(useMaterial3: true),
      themeMode: dark ? ThemeMode.dark : ThemeMode.light,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(disableAnimations: reduceMotion),
        child: ChefBotOverlay(
          routes: routes,
          repository: repository ?? _Menu(() => _menuWith([])),
          createOrderLoader: () => loadOrders ?? () => Stream.value(const []),
          sessionCache: sessionCache,
          child: child!,
        ),
      ),
      onGenerateRoute: (settings) => MaterialPageRoute<void>(
        settings: settings,
        builder: (context) {
          final page = Scaffold(
            appBar: AppBar(title: Text(settings.name!)),
            body: ListView.builder(
              itemExtent: 56,
              itemCount: 40,
              itemBuilder: (context, index) => ListTile(
                title: Text('Item $index'),
                onTap: () => Navigator.of(context).pushNamed('/orders'),
              ),
            ),
          );
          return cart != null && settings.name == '/menu'
              ? BlocProvider.value(
                  value: cart,
                  child: ChefBotCartScope(child: page),
                )
              : page;
        },
      ),
    ),
  );
  await tester.pumpAndSettle();
  return key.currentState!;
}

Future<void> openChat(WidgetTester tester) async {
  await tester.tap(_robot);
  await tester.pumpAndSettle();
}

Finder sendButton() => find.ancestor(
  of: find.byIcon(Icons.send_rounded),
  matching: find.byType(IconButton),
);

Future<void> send(WidgetTester tester, String message) async {
  await tester.enterText(find.byType(TextField), message);
  await tester.pump();
  await tester.tap(sendButton());
  await tester.pump();
}

void main() {
  testWidgets(
    'fixed expiry starts on the first chip and survives navigation and backgrounding',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final preferences = await SharedPreferences.getInstance();
      final cache = ChefSessionCache(
        preferences,
        () => 'fixture',
        now: tester.binding.clock.now,
      );
      final menu = _Menu(() => _menuWith([_burger]));
      final nav = await _mount(
        tester,
        reduceMotion: true,
        repository: menu,
        sessionCache: cache,
      );
      await openChat(tester);
      await tester.pump(const Duration(minutes: 2));
      expect(cache.read(tester.binding.clock.now()), isNull);
      await tester.tap(find.byKey(const ValueKey(ChefQuickReply.guide)));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(minutes: 2));
      await send(tester, 'Budget 500');
      await tester.pumpAndSettle();
      nav.pop();
      await tester.pumpAndSettle();
      nav.pushNamed('/customer_profile');
      await tester.pumpAndSettle();
      await openChat(tester);
      expect(find.text('Budget 500'), findsOneWidget);
      expect(find.byKey(const ValueKey(ChefQuickReply.alone)), findsOneWidget);
      for (final state in [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.paused,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(state);
      }
      await tester.pump(const Duration(minutes: 3));
      for (final state in [
        AppLifecycleState.hidden,
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(state);
      }
      await tester.pumpAndSettle();
      expect(find.text('Budget 500'), findsNothing);
      expect(find.byKey(const ValueKey(ChefQuickReply.guide)), findsOneWidget);
      await send(tester, 'Burgers');
      await tester.pumpAndSettle();
      expect(find.text(_burger.name), findsOneWidget);
      await tester.pump(const Duration(minutes: 5));
      await tester.pumpAndSettle();
      expect(find.text(_burger.name), findsNothing);
      nav.pop();
      await tester.pumpAndSettle();
    },
  );

  test(
    'persistent snapshot restores recommendation history and expires at the original instant',
    () async {
      SharedPreferences.setMockInitialValues({});
      final preferences = await SharedPreferences.getInstance();
      final menu = _Menu(() => _menuWith([_burger]));
      var time = DateTime(2026, 12, 7, 12);
      final start = time;
      var cache = ChefSessionCache(preferences, () => 'fixture');
      ChefChatCubit open() =>
          ChefChatCubit(menu, sessionCache: cache, now: () => time);
      var chat = open();
      expect(chat.startedAt, isNull);
      expect(chat.send('ظبطني يا فجله'), isTrue);
      expect(chat.startedAt, start);
      time = start.add(const Duration(minutes: 2));
      chat.send('Budget 500 for 2 people');
      chat.send('Burgers without onions');
      await Future<void>.delayed(Duration.zero);
      chat.send('هات غيره');
      await Future<void>.delayed(Duration.zero);
      expect(chat.startedAt, start);
      await chat.close();
      expect(cache.read(time), isNotNull);

      // Open a new cache instance from persisted preferences.
      cache = ChefSessionCache(preferences, () => 'fixture');
      time = start.add(const Duration(minutes: 4, seconds: 59));
      chat = open();
      expect(chat.startedAt!.isAtSameMomentAs(start), isTrue);
      expect(chat.partySize, 2);
      expect(chat.foodContext.budget, 500);
      expect(chat.foodContext.excluded, {'onion'});
      expect(chat.foodContext.displayedIds, {_burger.id});
      expect(chat.foodContext.rejectedIds, {_burger.id});
      expect(chat.foodContext.searchedCategories, {MealCategory.burgers});
      expect(chat.state.first.request, 'ظبطني يا فجله');
      expect(chat.state[2].reply!.meals.single, _burger);
      time = start.add(const Duration(minutes: 5));
      chat.refreshSession();
      expect(chat.state, isEmpty);
      expect(chat.foodContext.budget, isNull);
      expect(chat.foodContext.rejectedIds, isEmpty);
      expect(chat.partySize, isNull);
      expect(chat.guidedStep, isNull);
      expect(chat.send('Pick my meal'), isTrue);
      expect(chat.startedAt, time);
      await chat.close();
      cache.clear();
    },
  );

  test(
    'restoring after expiry discards pending questions and does not leak across owners',
    () async {
      SharedPreferences.setMockInitialValues({});
      final preferences = await SharedPreferences.getInstance();
      final menu = _Menu(() => _menuWith([]));
      var time = DateTime(2026, 12, 7, 12);
      var owner = 'customer-a';
      final cache = ChefSessionCache(preferences, () => owner);
      ChefChatCubit open(ChefSessionCache value) =>
          ChefChatCubit(menu, sessionCache: value, now: () => time);
      var chat = open(cache);
      chat.send('معايا 500');
      expect(chat.guidedStep, ChefGuidedStep.people);
      await chat.close();
      chat = open(cache);
      expect(chat.guidedStep, ChefGuidedStep.people);
      time = time.add(const Duration(minutes: 5));
      await chat.close();
      // Model relaunch without running the old process's queued expiration timer.
      final reopenedCache = ChefSessionCache(preferences, () => owner);
      chat = open(reopenedCache);
      expect(chat.state, isEmpty);
      expect(chat.foodContext.budget, isNull);
      chat.send('Budget 200');
      await chat.close();
      owner = 'customer-b';
      chat = open(reopenedCache);
      expect(chat.state, isEmpty);
      await chat.close();
      cache.clear();
      reopenedCache.clear();
    },
  );

  test(
    'recovery searches other categories using the group budget, then skips shown meals',
    () async {
      final pricey = _burger.copyWith(price: 260);
      final pizza = _burger.copyWith(
        id: 'pizza',
        name: 'Menu Pizza',
        price: 230,
        category: MealCategory.pizza,
      );
      final salad = _burger.copyWith(
        id: 'salad',
        name: 'Menu Salad',
        price: 140,
        category: MealCategory.salads,
      );
      final chat = ChefChatCubit(
        _Menu(() => _menuWith([pricey, pizza, salad])),
      );
      chat.send('معايا 500');
      expect(chat.guidedStep, ChefGuidedStep.people);
      chat.send('اتنين');
      expect(chat.guidedStep, ChefGuidedStep.preference);
      chat.send('برجر');
      await Future<void>.delayed(Duration.zero);
      expect(chat.state.last.reply!.meals, unorderedEquals([pizza, salad]));
      expect(chat.state.last.reply!.budget, 250);
      expect(chat.foodContext.categories, {MealCategory.burgers});
      expect(
        chat.foodContext.searchedCategories,
        contains(MealCategory.burgers),
      );
      chat.send('هات غيره');
      await Future<void>.delayed(Duration.zero);
      expect(chat.foodContext.rejectedIds, {pizza.id, salad.id});
      expect(chat.state.last.reply!.outcome, ChefMenuOutcome.exhausted);
      final original = chat.state.last.reply!.message;
      chat.send('ظبطني يا فجله');
      await Future<void>.delayed(Duration.zero);
      expect(chat.guidedStep, isNull);
      expect(chat.foodContext.budget, 500);
      expect(chat.partySize, 2);
      expect(chat.state.last.reply!.message, isNot(original));
      expect(chat.state.last.reply!.meals, isEmpty);
      var lastMessage = chat.state.last.reply!.message;
      for (var attempt = 0; attempt < 3; attempt++) {
        chat.send('هات غيره');
        await Future<void>.delayed(Duration.zero);
        final reply = chat.state.last.reply!;
        expect(reply.meals, isEmpty);
        expect(reply.message, isNot(lastMessage));
        lastMessage = reply.message;
      }
      await chat.close();
    },
  );

  test(
    'a pending menu lookup resumes after reopening and an expired result cannot return',
    () async {
      SharedPreferences.setMockInitialValues({});
      final preferences = await SharedPreferences.getInstance();
      var time = DateTime(2026, 12, 7, 12);
      final cache = ChefSessionCache(preferences, () => 'fixture');
      final delayed = StreamController<RemoteMealsSnapshot>();
      final menu = _Menu(() => delayed.stream);
      var chat = ChefChatCubit(menu, sessionCache: cache, now: () => time);
      final start = time;
      chat.send('Burgers');
      expect(chat.isLoading, isTrue);
      await chat.close();
      await delayed.close();
      expect(cache.read(time), isNotNull);

      final reopenedCache = ChefSessionCache(preferences, () => 'fixture');
      final freshMenu = StreamController<RemoteMealsSnapshot>();
      chat = ChefChatCubit(
        _Menu(() => freshMenu.stream),
        sessionCache: reopenedCache,
        now: () => time,
      );
      expect(chat.state.single.request, 'Burgers');
      expect(chat.isLoading, isTrue);
      await freshMenu.addStream(_menuWith([_burger]));
      await Future<void>.delayed(Duration.zero);
      expect(chat.state.single.reply!.meals, [_burger]);
      await freshMenu.close();

      final lateMenu = StreamController<RemoteMealsSnapshot>();
      await chat.close();
      chat = ChefChatCubit(
        _Menu(() => lateMenu.stream),
        sessionCache: reopenedCache,
        now: () => time,
      );
      chat.send('Show alternatives');
      time = start.add(ChefSessionCache.duration);
      chat.refreshSession();
      await lateMenu.addStream(_menuWith([_burger]));
      await Future<void>.delayed(Duration.zero);
      expect(chat.state, isEmpty);
      await lateMenu.close();
      await chat.close();
    },
  );

  testWidgets(
    'contextual chips trigger budget, recovery, menu and retry actions',
    (tester) async {
      var failed = false;
      var meals = [_burger];
      await _mount(
        tester,
        reduceMotion: true,
        repository: _Menu(
          () => failed
              ? Stream.error(StateError('menu unavailable'))
              : _menuWith(meals),
        ),
      );
      await openChat(tester);
      Finder chip(ChefQuickReply value) => find.byKey(ValueKey(value));
      Future<void> tap(ChefQuickReply value) async {
        await tester.ensureVisible(chip(value));
        await tester.tap(chip(value));
        await tester.pumpAndSettle();
      }

      await tap(ChefQuickReply.budget);
      expect(find.text('What’s the total meal budget?'), findsOneWidget);
      await tap(ChefQuickReply.budget200);
      await tap(ChefQuickReply.alone);
      expect(chip(ChefQuickReply.choose), findsOneWidget);
      await tap(ChefQuickReply.burgers);
      expect(chip(ChefQuickReply.mealDetails), findsOneWidget);
      await tap(ChefQuickReply.other);
      expect(chip(ChefQuickReply.widen), findsOneWidget);
      await tap(ChefQuickReply.widen);
      expect(chip(ChefQuickReply.raise), findsOneWidget);
      await tap(ChefQuickReply.raise);
      expect(chip(ChefQuickReply.largerBudget), findsOneWidget);
      await tap(ChefQuickReply.largerBudget);
      expect(chip(ChefQuickReply.menu), findsOneWidget);
      failed = true;
      await tap(ChefQuickReply.menu);
      expect(chip(ChefQuickReply.retry), findsOneWidget);
      failed = false;
      meals = [];
      await tap(ChefQuickReply.retry);
      expect(
        find.text('There are no meals available on the menu right now.'),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'meal and order action chips use the existing details, cart and order routes',
    (tester) async {
      final repo = _Cart();
      final cart = CartCubit(repo: repo);
      addTearDown(cart.close);
      final navigator = await _mount(
        tester,
        reduceMotion: true,
        cart: cart,
        repository: _Menu(() => _menuWith([_burger])),
        loadOrders: () =>
            Stream.value([_customerOrder('302', OrderStatus.ready)]),
      );
      await openChat(tester);
      Future<void> tap(ChefQuickReply value) async {
        final chip = find.byKey(ValueKey(value));
        await tester.ensureVisible(chip);
        await tester.tap(chip);
        await tester.pumpAndSettle();
      }

      await tap(ChefQuickReply.track);
      await tap(ChefQuickReply.status);
      expect(find.text('Order status'), findsWidgets);
      await tap(ChefQuickReply.details);
      expect(find.text('Order details'), findsWidgets);
      await tap(ChefQuickReply.orders);
      expect(_chat, findsNothing);
      navigator.pop();
      await tester.pumpAndSettle();
      await send(tester, 'Burgers');
      await tester.pumpAndSettle();
      await tap(ChefQuickReply.mealDetails);
      expect(find.byType(MealDetailsScreen), findsOneWidget);
      navigator.pop();
      await tester.pumpAndSettle();
      await tap(ChefQuickReply.addMeal);
      expect(repo.items.values.single.mealId, _burger.id);
      expect(repo.items.values.single.quantity, 1);
    },
  );
  testWidgets('quick replies accept mouse wheel scrolling without submitting', (
    tester,
  ) async {
    await _mount(tester, reduceMotion: true);
    tester.view.physicalSize = const Size(320, 700);
    await tester.pumpAndSettle();
    await tester.tap(_robot);
    await tester.pumpAndSettle();
    final chips = find.byType(ChefQuickReplies);
    final scrollable = find.descendant(
      of: chips,
      matching: find.byType(Scrollable),
    );
    await tester.sendEventToBinding(
      PointerScrollEvent(
        position: tester.getCenter(chips),
        kind: PointerDeviceKind.mouse,
        scrollDelta: const Offset(120, 0),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      tester.state<ScrollableState>(scrollable).position.pixels,
      greaterThan(0),
    );
    expect(find.text('Checking your orders…'), findsNothing);
    final track = find.byKey(const ValueKey(ChefQuickReply.track));
    await tester.ensureVisible(track);
    await tester.tap(track);
    await tester.pumpAndSettle();
    expect(find.text('Open My Orders'), findsOneWidget);
  });

  test(
    'Egyptian hunger prompts vary without fetching menu or repeating the greeting',
    () async {
      final cubit = ChefChatCubit(
        _Menu(() => throw StateError('Hunger prompts do not need a menu read')),
      );
      expect(cubit.send('أنا جعان.'), isTrue);
      expect(cubit.send('هموت من الجوع'), isTrue);
      expect(cubit.state.map((turn) => turn.reply?.message), [
        'What are you in the mood for?',
        'Hungry? Let’s fix that. Something light or a full meal?',
      ]);
      await cubit.close();
    },
  );

  testWidgets(
    'Arabic quick replies guide a group without duplicate messages or cart writes',
    (tester) async {
      final repository = _Cart();
      final cart = CartCubit(repo: repository);
      addTearDown(cart.close);
      final requiredUpgrade = _burger.copyWith(
        id: 'required-upgrade',
        name: 'Premium Burger',
        customizationGroups: const [
          MealOptionGroup(
            name: 'Size',
            required: true,
            minSelections: 1,
            options: [MealOption(name: 'Large', priceAdjustment: 25)],
          ),
        ],
      );
      await _mount(
        tester,
        reduceMotion: true,
        locale: const Locale('ar'),
        cart: cart,
        repository: _Menu(() => _menuWith([_burger, requiredUpgrade])),
      );
      tester.view.physicalSize = const Size(320, 740);
      await tester.pumpAndSettle();
      await openChat(tester);
      final guide = find.byKey(const ValueKey(ChefQuickReply.guide));
      await tester.tap(guide);
      await tester.tap(guide, warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(find.text('ظبطني يا فجله'), findsOneWidget);
      expect(
        find.text('على عيني! معاكوا كام وهنأكل كام واحد؟'),
        findsOneWidget,
      );
      await send(tester, '٢٥٠ جنيه وإحنا اتنين');
      await tester.pumpAndSettle();
      expect(
        find.text('تحبوا برجر ولا بيتزا، ولا أختارلكوا أنا؟'),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const ValueKey(ChefQuickReply.choose)));
      await tester.pumpAndSettle();
      expect(find.text(_burger.name), findsOneWidget);
      expect(find.text(requiredUpgrade.name), findsNothing);
      expect(find.textContaining('220.00'), findsOneWidget);
      expect(find.byKey(const ValueKey(ChefQuickReply.other)), findsOneWidget);
      expect(repository.items, isEmpty);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'guide reuses budget and food preferences and accepts a bare people count',
    (tester) async {
      await _mount(
        tester,
        reduceMotion: true,
        repository: _Menu(() => _menuWith([_burger])),
      );
      await openChat(tester);
      await send(tester, 'Burgers under 250');
      await tester.pumpAndSettle();
      await send(tester, 'فجله ظبطني');
      await tester.pumpAndSettle();
      expect(
        find.text('Got the budget. How many people are eating?'),
        findsOneWidget,
      );
      await send(tester, '٢');
      await tester.pumpAndSettle();
      expect(find.textContaining('220.00'), findsOneWidget);
      expect(
        find.text('What do you fancy: burgers, pizza, or shall I pick?'),
        findsNothing,
      );
    },
  );

  testWidgets(
    'robot thinks, smiles at recommendations and celebrates only successful cart actions',
    (tester) async {
      final repository = _Cart();
      final cart = CartCubit(repo: repository);
      addTearDown(cart.close);
      await _mount(
        tester,
        reduceMotion: true,
        cart: cart,
        repository: _Menu(() async* {
          await Future<void>.delayed(const Duration(milliseconds: 300));
          yield const RemoteMealsSnapshot(
            meals: [_burger],
            isFromCache: false,
            hasPendingWrites: false,
          );
        }),
      );
      await openChat(tester);
      ChefRobotMood mood() => tester.widget<ChefRobotAvatar>(_robot).mood;
      await send(tester, 'Show me burgers');
      expect(mood(), ChefRobotMood.thinking);
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pump();
      expect(mood(), ChefRobotMood.recommending);
      await tester.ensureVisible(find.text('Add to Cart'));
      await tester.tap(find.text('Add to Cart'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pump();
      expect(mood(), ChefRobotMood.celebrating);
      final transform = tester.widget<Transform>(
        find.descendant(of: _robot, matching: find.byType(Transform)).first,
      );
      expect(transform.transform.storage[13], 0);
      expect(repository.items.values.single.mealId, _burger.id);
    },
  );

  testWidgets(
    'authorized order progress shows the current step and a separate cancelled state',
    (tester) async {
      final controller = StreamController<List<OrderModel>>();
      addTearDown(controller.close);
      await _mount(
        tester,
        reduceMotion: true,
        loadOrders: () => controller.stream,
      );
      await openChat(tester);
      await send(tester, 'الأوردر فين؟');
      controller.add([_customerOrder('105', OrderStatus.ready)]);
      await tester.pumpAndSettle();
      expect(
        tester.widget<ChefOrderProgress>(find.byType(ChefOrderProgress)).status,
        OrderStatus.ready,
      );
      expect(
        find.descendant(
          of: find.byType(ChefOrderProgress),
          matching: find.text('Delivered'),
        ),
        findsOneWidget,
      );
      controller.add([_customerOrder('105', OrderStatus.canceled)]);
      await tester.pumpAndSettle();
      expect(find.text('Order was cancelled'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(ChefOrderProgress),
          matching: find.text('Delivered'),
        ),
        findsNothing,
      );
      controller.add([]);
      await tester.pumpAndSettle();
      expect(find.byType(ChefOrderProgress), findsNothing);
    },
  );

  testWidgets(
    'Arabic budget survives an order turn and clears on a fresh chat',
    (tester) async {
      final premium = _burger.copyWith(
        id: 'premium',
        name: 'Premium Burger',
        price: 270,
      );
      final navigator = await _mount(
        tester,
        locale: const Locale('ar'),
        reduceMotion: true,
        repository: _Menu(() => _menuWith([_burger, premium])),
        loadOrders: () =>
            Stream.value([_customerOrder('302', OrderStatus.ready)]),
      );
      await openChat(tester);
      await send(tester, 'معايا ٢٥٠ جنيه.');
      await tester.pumpAndSettle();
      expect(find.textContaining('الميزانية معايا'), findsOneWidget);
      await send(tester, 'آخر أوردر ليا فين؟');
      await tester.pumpAndSettle();
      await send(tester, 'طب كان بكام؟');
      await tester.pumpAndSettle();
      expect(find.textContaining(r'$198.00'), findsWidgets);
      await send(tester, 'عايز برجر');
      await tester.pumpAndSettle();
      expect(find.text(_burger.name), findsWidgets);
      expect(find.text('Premium Burger'), findsNothing);
      navigator.pop();
      await tester.pumpAndSettle();
      await openChat(tester);
      await send(tester, 'عايز برجر');
      await tester.pumpAndSettle();
      expect(find.text('Premium Burger'), findsOneWidget);
    },
  );

  testWidgets(
    'meal details reuses the existing screen and its selected customization',
    (tester) async {
      final repo = _Cart();
      final cart = CartCubit(repo: repo);
      addTearDown(cart.close);
      final meal = _burger.copyWith(
        customizationGroups: const [
          MealOptionGroup(
            name: 'Patty',
            required: true,
            minSelections: 1,
            options: [
              MealOption(name: 'Single'),
              MealOption(name: 'Double', priceAdjustment: 35),
            ],
          ),
        ],
      );
      await _mount(
        tester,
        reduceMotion: true,
        cart: cart,
        repository: _Menu(() => _menuWith([meal])),
      );
      await openChat(tester);
      await send(tester, 'Burgers under 200');
      await tester.pumpAndSettle();
      await tester.tap(find.text('View Details'));
      await tester.pumpAndSettle();
      final details = find.byType(MealDetailsScreen);
      expect(details, findsOneWidget);
      expect(repo.items, isEmpty);
      await tester.scrollUntilVisible(
        find.text('Double'),
        180,
        scrollable: find
            .descendant(of: details, matching: find.byType(Scrollable))
            .first,
      );
      await tester.tap(find.text('Double'));
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining('145.00'));
      await tester.pumpAndSettle();
      expect(_chat, findsOneWidget);
      expect(repo.items.values.single.mealId, meal.id);
      expect(repo.items.values.single.unitPrice, 145);
      expect(repo.items.values.single.selectedOptions, {'Patty': 'Double'});
    },
  );

  test(
    'optional recommendation ranker accepts only eligible IDs and retains local menu objects',
    () async {
      final second = _burger.copyWith(
        id: 'second',
        price: 150,
        ratingAverage: 4,
      );
      final expensive = _burger.copyWith(id: 'expensive', price: 300);
      for (final permitted in [true, false]) {
        final ranker = _Ranker(
          (ids) => permitted ? ids.reversed.toList() : ['unknown', ids.first],
        );
        final cubit = ChefChatCubit(
          _Menu(() => _menuWith([_burger, second, expensive])),
          recommendationProvider: ranker,
        );
        final result = cubit.stream.firstWhere(
          (turns) => turns.last.reply != null,
        );
        expect(cubit.send('Burgers under 200'), isTrue);
        final reply = (await result).last.reply!;
        expect(ranker.candidates, [_burger.id, second.id]);
        expect(reply.meals, permitted ? [second, _burger] : [_burger, second]);
        await cubit.close();
      }
    },
  );

  testWidgets('Fagla greeting remains one exact Arabic message on rebuild', (
    tester,
  ) async {
    await _mount(tester, locale: const Locale('ar'), reduceMotion: true);
    await openChat(tester);
    const greeting =
        'معاك فجله يا نجم، جعان ولا جاي تتمنظر؟ قول نفسك في إيه وأنا أظبطهولك!';
    expect(find.text('فجله'), findsOneWidget);
    expect(find.text(greeting), findsOneWidget);
    tester.view.physicalSize = const Size(360, 680);
    await tester.pumpAndSettle();
    expect(find.text(greeting), findsOneWidget);
  });

  testWidgets('Arabic order status card fits a narrow light-theme screen', (
    tester,
  ) async {
    await _mount(
      tester,
      locale: const Locale('ar'),
      reduceMotion: true,
      loadOrders: () =>
          Stream.value([_customerOrder('302', OrderStatus.delivered)]),
    );
    tester.view.physicalSize = const Size(320, 740);
    await tester.pumpAndSettle();
    await openChat(tester);
    await send(tester, 'هو الطلب اتسلم؟');
    await tester.pumpAndSettle();
    expect(
      find.text('بالهنا والشفا يا نجم! الأوردر ظاهر عندي إنه اتسلّم.'),
      findsOneWidget,
    );
    expect(find.text('عرض التفاصيل'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('closing chat cancels its pending order listener', (
    tester,
  ) async {
    var canceled = false;
    final controller = StreamController<List<OrderModel>>(
      onCancel: () => canceled = true,
    );
    addTearDown(controller.close);
    final navigator = await _mount(
      tester,
      reduceMotion: true,
      loadOrders: () => controller.stream,
    );
    await openChat(tester);
    await send(tester, 'Show my orders');
    expect(find.text('Checking your orders…'), findsOneWidget);
    navigator.pop();
    await tester.pumpAndSettle();
    expect(canceled, isTrue);
    expect(_robot, findsOneWidget);
  });

  testWidgets(
    'live order selection, follow-up totals and existing read-only details',
    (tester) async {
      setupFirebaseCoreMocks();
      await tester.runAsync(Firebase.initializeApp);
      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMessageHandler(
        'dev.flutter.pigeon.cloud_firestore_platform_interface.FirebaseFirestoreHostApi.querySnapshot',
        (_) async => const StandardMessageCodec().encodeMessage(['fagla-test']),
      );
      messenger.setMockMethodCallHandler(
        const MethodChannel(
          'plugins.flutter.io/firebase_firestore/query/fagla-test',
        ),
        (_) async => null,
      );
      final controller = StreamController<List<OrderModel>>();
      addTearDown(controller.close);
      final newest = _customerOrder('302', OrderStatus.pending);
      final earlier = _customerOrder('301', OrderStatus.preparing, date: 1);
      var loads = 0;
      final navigator = await _mount(
        tester,
        reduceMotion: true,
        loadOrders: () {
          loads++;
          return controller.stream;
        },
      );
      tester.view.physicalSize = const Size(390, 1280);
      await tester.pumpAndSettle();
      await openChat(tester);
      await send(tester, 'Where is my order?');
      expect(find.text('Checking your orders…'), findsOneWidget);
      controller.add([earlier, newest]);
      await tester.pumpAndSettle();
      expect(
        find.text('I found more than one order. Which one do you mean?'),
        findsOneWidget,
      );
      expect(find.byType(ChefOrderCard), findsNWidgets(2));
      final second = find.ancestor(
        of: find.text('Order #301'),
        matching: find.byType(ChefOrderCard),
      );
      final select = find.descendant(
        of: second,
        matching: find.text('Select order'),
      );
      await tester.ensureVisible(select);
      await tester.tap(select);
      await tester.pumpAndSettle();
      await send(tester, 'How much was it?');
      await tester.pumpAndSettle();
      expect(
        find.text('Here’s the total recorded on your order.'),
        findsOneWidget,
      );
      expect(find.textContaining(r'$198.00'), findsWidgets);
      expect(find.text('2×'), findsWidgets);
      expect(find.text('Private name'), findsNothing);
      final details = find.text('View Details').last;
      await tester.ensureVisible(details);
      await tester.tap(details);
      await tester.pumpAndSettle();
      final screen = tester.widget<CustomerOrderDetailsScreen>(
        find.byType(CustomerOrderDetailsScreen),
      );
      expect(screen.orderId, earlier.docId);
      expect(screen.confirmDelivery, isNull);
      expect(screen.onRateMeal, isNull);
      expect(_robot, findsNothing);
      navigator.pop();
      await tester.pumpAndSettle();
      expect(find.text('How much was it?'), findsOneWidget);
      await send(tester, 'What notes did I leave?');
      await tester.pumpAndSettle();
      expect(find.text('Sauce on the side'), findsOneWidget);
      expect(find.textContaining('No onions'), findsOneWidget);
      expect(loads, 1);
    },
  );

  testWidgets(
    'order replies use current status and disappear when access is revoked',
    (tester) async {
      final controller = StreamController<List<OrderModel>>();
      addTearDown(controller.close);
      await _mount(
        tester,
        reduceMotion: true,
        loadOrders: () => controller.stream,
      );
      await openChat(tester);
      await send(tester, 'Where is my order?');
      controller.add([_customerOrder('302', OrderStatus.pending)]);
      await tester.pumpAndSettle();
      expect(
        find.text('Your order is in and is still waiting to be prepared.'),
        findsOneWidget,
      );
      controller.add([_customerOrder('302', OrderStatus.ready)]);
      await tester.pumpAndSettle();
      expect(
        find.text('Good news! Your order is marked ready.'),
        findsOneWidget,
      );
      expect(find.text('Where is my order?'), findsOneWidget);
      controller.add([]);
      await tester.pumpAndSettle();
      expect(find.byType(ChefOrderCard), findsNothing);
      expect(find.text('Open My Orders'), findsOneWidget);
    },
  );

  for (final code in ['permission-denied', 'unavailable']) {
    testWidgets(
      'order error $code keeps food chat usable and offers My Orders',
      (tester) async {
        await _mount(
          tester,
          reduceMotion: true,
          repository: _Menu(() => _menuWith([_burger])),
          loadOrders: () => Stream.error(
            FirebaseException(plugin: 'cloud_firestore', code: code),
          ),
        );
        await openChat(tester);
        await send(tester, 'Show my orders');
        await tester.pumpAndSettle();
        expect(
          find.text(
            code == 'permission-denied'
                ? 'Order access was denied. Please contact the restaurant.'
                : 'We couldn’t load your orders. Please try again.',
          ),
          findsOneWidget,
        );
        expect(find.text('Open My Orders'), findsOneWidget);
        await send(tester, 'Show me burgers');
        await tester.pumpAndSettle();
        expect(find.text(_burger.name), findsOneWidget);
      },
    );
  }

  testWidgets(
    'order mutations explain the existing workflow without reading or writing orders',
    (tester) async {
      var loads = 0;
      await _mount(
        tester,
        reduceMotion: true,
        loadOrders: () {
          loads++;
          return Stream.value([_customerOrder('302', OrderStatus.ready)]);
        },
      );
      await openChat(tester);
      await send(tester, 'Confirm delivery');
      await tester.pumpAndSettle();
      expect(find.text('Open My Orders'), findsOneWidget);
      expect(find.byType(ChefOrderCard), findsNothing);
      expect(loads, 0);
      await tester.tap(find.text('Open My Orders'));
      await tester.pumpAndSettle();
      expect(find.text('/orders'), findsOneWidget);
      expect(_robot, findsNothing);
    },
  );

  testWidgets(
    'Arabic budget recommendations and cards render in RTL dark theme',
    (tester) async {
      await _mount(
        tester,
        locale: const Locale('ar'),
        dark: true,
        reduceMotion: true,
        repository: _Menu(
          () => _menuWith([
            _burger,
            _burger.copyWith(
              id: 'higher-priced',
              name: 'Premium Burger',
              price: 150,
            ),
          ]),
        ),
      );
      await openChat(tester);
      await send(tester, 'معايا ١٢٠ جنيه وعايز برجر');
      await tester.pumpAndSettle();
      expect(Directionality.of(tester.element(_chat)), TextDirection.rtl);
      expect(find.text(_burger.name), findsOneWidget);
      expect(find.text('Premium Burger'), findsNothing);
      expect(find.text('110.00'), findsOneWidget);
      expect(find.text('أضف إلى السلة'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('closing while the menu is loading cancels the read', (
    tester,
  ) async {
    var cancelled = false;
    final pending = StreamController<RemoteMealsSnapshot>(
      onCancel: () => cancelled = true,
    );
    addTearDown(pending.close);
    final navigator = await _mount(
      tester,
      reduceMotion: true,
      repository: _Menu(() => pending.stream),
    );
    await openChat(tester);
    await send(tester, 'Show me burgers');
    expect(find.text('Checking the menu…'), findsOneWidget);
    navigator.pop();
    await tester.pumpAndSettle();
    expect(cancelled, isTrue);
    expect(_robot, findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'send rejects whitespace, handles keyboard, and renders real meal data',
    (tester) async {
      await _mount(
        tester,
        reduceMotion: true,
        repository: _Menu(() => _menuWith([_burger])),
      );
      await openChat(tester);
      await tester.enterText(find.byType(TextField), '  \n  ');
      await tester.pump();
      expect(tester.widget<IconButton>(sendButton()).onPressed, isNull);
      await tester.testTextInput.receiveAction(TextInputAction.send);
      await tester.enterText(
        find.byType(TextField),
        'Show me burgers under 120',
      );
      await tester.testTextInput.receiveAction(TextInputAction.send);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Checking the menu…'), findsNothing);
      expect(find.text('Show me burgers under 120'), findsOneWidget);
      expect(
        tester.widget<TextField>(find.byType(TextField)).controller!.text,
        isEmpty,
      );
      expect(find.text(_burger.name), findsOneWidget);
      expect(find.text(_burger.description), findsOneWidget);
      expect(find.text('110.00'), findsOneWidget);
      expect(
        find.textContaining('4.5 (12)', findRichText: true),
        findsOneWidget,
      );
      expect(find.text('Unconfirmed'), findsNothing);
    },
  );

  testWidgets(
    'loading guards repeated sends and retry keeps the existing turn',
    (tester) async {
      var calls = 0;
      await _mount(
        tester,
        reduceMotion: true,
        repository: _Menu(() {
          calls++;
          return calls == 1
              ? Future<RemoteMealsSnapshot>.delayed(
                  const Duration(milliseconds: 300),
                  () => throw StateError('Menu offline'),
                ).asStream()
              : _menuWith([_burger]);
        }),
      );
      await openChat(tester);
      await send(tester, 'Recommend a burger');
      expect(find.text('Checking the menu…'), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'Keep this draft');
      await tester.testTextInput.receiveAction(TextInputAction.send);
      await tester.pump();
      expect(tester.widget<IconButton>(sendButton()).onPressed, isNull);
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();
      expect(
        find.text(
          'I couldn’t load the menu. Check your connection and try again.',
        ),
        findsOneWidget,
      );
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      expect(calls, 2);
      expect(find.text('Recommend a burger'), findsOneWidget);
      expect(find.text(_burger.name), findsOneWidget);
      expect(
        tester.widget<TextField>(find.byType(TextField)).controller!.text,
        'Keep this draft',
      );
    },
  );

  testWidgets(
    'cart uses the existing cubit, preserves quantity, and reports errors',
    (tester) async {
      final repository = _Cart();
      final cart = CartCubit(repo: repository);
      addTearDown(cart.close);
      await cart.addToCart(_burger);
      await _mount(
        tester,
        reduceMotion: true,
        cart: cart,
        repository: _Menu(() => _menuWith([_burger])),
      );
      await openChat(tester);
      await send(tester, 'Show burgers');
      await tester.pumpAndSettle();
      expect(repository.items.values.single.quantity, 1);
      await tester.ensureVisible(find.text('Add to Cart'));
      await tester.tap(find.text('Add to Cart'));
      await tester.pumpAndSettle();
      expect(repository.items.values.single.mealId, _burger.id);
      expect(repository.items.values.single.quantity, 2);
      expect(find.text('Added to your cart.'), findsOneWidget);
      repository.shouldFail = true;
      await tester.tap(find.text('Add to Cart'));
      await tester.pumpAndSettle();
      expect(repository.items.values.single.quantity, 2);
      expect(
        find.text('Couldn’t add the meal to your cart. Please try again.'),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'required options use the existing picker and reject a selected price over budget',
    (tester) async {
      final repository = _Cart();
      final cart = CartCubit(repo: repository);
      addTearDown(cart.close);
      final burger = _burger.copyWith(
        customizationGroups: const [
          MealOptionGroup(
            name: 'Patty',
            required: true,
            minSelections: 1,
            options: [
              MealOption(name: 'Single'),
              MealOption(name: 'Double', priceAdjustment: 35),
            ],
          ),
        ],
      );
      await _mount(
        tester,
        reduceMotion: true,
        cart: cart,
        repository: _Menu(() => _menuWith([burger])),
      );
      await openChat(tester);
      await send(tester, 'Burger under 120');
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Add to Cart'));
      await tester.tap(find.text('Add to Cart'));
      await tester.pumpAndSettle();
      expect(find.text('REQUIRED'), findsOneWidget);
      expect(repository.items, isEmpty);
      await tester.tap(find.text('Double'));
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining('145.00'));
      await tester.pumpAndSettle();
      expect(repository.items, isEmpty);
      expect(
        find.text(
          'Those options go over your meal budget. Try a different selection.',
        ),
        findsOneWidget,
      );
      await tester.tap(find.text('Add to Cart'));
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining('110.00').last);
      await tester.pumpAndSettle();
      expect(repository.items.values.single.selectedOptions, {
        'Patty': 'Single',
      });
      expect(repository.items.values.single.unitPrice, 110);
    },
  );

  testWidgets('cached meals are marked and a sold-out meal is not added', (
    tester,
  ) async {
    var calls = 0;
    final repository = _Cart();
    final cart = CartCubit(repo: repository);
    addTearDown(cart.close);
    await _mount(
      tester,
      reduceMotion: true,
      cart: cart,
      repository: _Menu(
        () => ++calls == 1 ? _menuWith([_burger], cached: true) : _menuWith([]),
      ),
    );
    await openChat(tester);
    await send(tester, 'burger');
    await tester.pumpAndSettle();
    expect(find.text('Unconfirmed'), findsOneWidget);
    await tester.ensureVisible(find.text('Add to Cart'));
    await tester.tap(find.text('Add to Cart'));
    await tester.pumpAndSettle();
    expect(find.text('This meal is no longer available.'), findsOneWidget);
    expect(repository.items, isEmpty);
  });

  testWidgets(
    'latest turn scrolls into view, and reopening starts a fresh chat',
    (tester) async {
      final navigator = await _mount(
        tester,
        reduceMotion: true,
        repository: _Menu(() => _menuWith([])),
      );
      await openChat(tester);
      for (var index = 0; index < 9; index++) {
        await send(tester, 'Recommend burgers under ${100 + index}');
        await tester.pumpAndSettle();
      }
      final list = tester.widget<ListView>(
        find.descendant(of: _chat, matching: find.byType(ListView)),
      );
      expect(list.controller!.offset, greaterThan(0));
      expect(
        find.text('Recommend burgers under 108').hitTestable(),
        findsOneWidget,
      );
      navigator.pop();
      await tester.pumpAndSettle();
      await openChat(tester);
      expect(find.text('Recommend burgers under 108'), findsNothing);
      expect(
        tester.widget<TextField>(find.byType(TextField)).controller!.text,
        isEmpty,
      );
    },
  );

  testWidgets('exactly one robot on each named and marked customer route', (
    tester,
  ) async {
    final navigator = await _mount(tester);
    for (final route in _customerRoutes) {
      navigator.pushNamed(route);
      await tester.pumpAndSettle();
      expect(_robot, findsOneWidget, reason: route);
    }
    navigator.push(
      MaterialPageRoute<void>(
        settings: const ChefBotCustomerRoute(),
        builder: (_) => const Scaffold(body: Text('Meal or order details')),
      ),
    );
    await tester.pumpAndSettle();
    expect(_robot, findsOneWidget);
  });

  for (final route in [
    '/',
    '/welcome',
    '/role_selection',
    '/login',
    '/register',
    '/forgot_password',
    '/chef',
    '/admin',
  ]) {
    testWidgets('robot is hidden on $route', (tester) async {
      await _mount(tester, initialRoute: route);
      expect(_robot, findsNothing);
    });
  }

  testWidgets('unnamed staff pages and modal sheets cover the robot', (
    tester,
  ) async {
    final navigator = await _mount(tester);
    for (final route in <Route<void>>[
      MaterialPageRoute<void>(
        builder: (_) => const Scaffold(body: Text('Staff')),
      ),
      DialogRoute<void>(
        context: navigator.context,
        builder: (_) => const AlertDialog(content: Text('Modal')),
      ),
    ]) {
      navigator.push(route);
      await tester.pumpAndSettle();
      expect(_robot, findsNothing);
      navigator.pop();
      await tester.pumpAndSettle();
      expect(_robot, findsOneWidget);
    }
  });

  testWidgets('finger drag follows both axes and release never opens chat', (
    tester,
  ) async {
    await _mount(tester);
    final start = tester.getCenter(_robot);
    final finger = await tester.startGesture(start);
    await finger.moveBy(const Offset(-62, 0));
    await tester.pump();
    expect(tester.getCenter(_robot), start + const Offset(-62, 0));
    await finger.moveBy(const Offset(0, -156));
    await tester.pump();
    final released = start + const Offset(-62, -156);
    expect(tester.getCenter(_robot), released);
    await finger.up();
    await tester.pumpAndSettle();
    expect(tester.getCenter(_robot), released);
    expect(_chat, findsNothing);
  });

  testWidgets('robot clamps to safe insets, keyboard and resized window', (
    tester,
  ) async {
    tester.view.viewPadding = const FakeViewPadding(
      left: 24,
      top: 28,
      bottom: 30,
    );
    await _mount(tester);
    await tester.drag(_robot, const Offset(-800, -800));
    await tester.pumpAndSettle();
    final upper = tester.getRect(_robot);
    expect(upper.left, greaterThanOrEqualTo(24));
    expect(upper.top, greaterThanOrEqualTo(28));
    await tester.drag(_robot, const Offset(900, 900));
    await tester.pumpAndSettle();
    expect(tester.getRect(_robot).right, lessThanOrEqualTo(390));
    expect(tester.getRect(_robot).bottom, lessThan(820 - 30));
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    await tester.pumpAndSettle();
    expect(tester.getRect(_robot).bottom, lessThan(820 - 300));
    tester.view.viewInsets = const FakeViewPadding();
    tester.view.physicalSize = const Size(820, 390);
    await tester.pumpAndSettle();
    expect(tester.getRect(_robot).bottom, lessThan(390));
  });

  testWidgets(
    'small finger movement taps once and steam finishes before chat',
    (tester) async {
      final navigator = await _mount(tester);
      final finger = await tester.startGesture(tester.getCenter(_robot));
      await finger.moveBy(const Offset(3, -2));
      await finger.up();
      await tester.pump();
      await tester.tap(_robot);
      await tester.pump(const Duration(milliseconds: 160));
      expect(
        find.byWidgetPredicate(
          (widget) =>
              widget is CustomPaint && widget.painter is ChefSteamPainter,
        ),
        findsOneWidget,
      );
      expect(_chat, findsNothing);
      await tester.pump(const Duration(milliseconds: 260));
      await tester.pumpAndSettle();
      expect(_chat, findsOneWidget);
      expect(_robot, findsOneWidget); // The avatar in the chat header.
      expect(
        find.byWidgetPredicate(
          (widget) =>
              widget is Semantics && widget.properties.label == 'Open Fagla',
        ),
        findsNothing,
      );
      expect(tester.takeException(), isNull);
      navigator.pop();
      await tester.pumpAndSettle();
      expect(
        navigator.canPop(),
        isTrue,
      ); // Only the initial menu and root remain.
      expect(find.text('/menu'), findsOneWidget);
      expect(_chat, findsNothing);
    },
  );

  testWidgets(
    'customer navigation and both Back paths preserve position and scroll',
    (tester) async {
      final navigator = await _mount(tester);
      await tester.drag(_robot, const Offset(-100, -200));
      await tester.pumpAndSettle();
      final placed = tester.getCenter(_robot);
      await tester.tap(find.text('Item 0'));
      await tester.pumpAndSettle();
      expect(find.text('/orders'), findsOneWidget);
      expect(tester.getCenter(_robot), placed);
      await tester.drag(find.byType(ListView), const Offset(0, -300));
      await tester.pumpAndSettle();
      final scroll = tester
          .state<ScrollableState>(find.byType(Scrollable))
          .position;
      final offset = scroll.pixels;
      expect(offset, greaterThan(0));

      await tester.tap(_robot);
      await tester.pumpAndSettle();
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('/orders'), findsOneWidget);
      expect(tester.getCenter(_robot), placed);
      expect(scroll.pixels, offset);

      await tester.tap(_robot);
      await tester.pumpAndSettle();
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(find.text('/orders'), findsOneWidget);
      expect(tester.getCenter(_robot), placed);
      expect(scroll.pixels, offset);
      navigator.pop();
      await tester.pumpAndSettle();
      expect(find.text('/menu'), findsOneWidget);
      expect(tester.getCenter(_robot), placed);
    },
  );

  for (final locale in ['en', 'ar']) {
    for (final dark in [false, true]) {
      testWidgets('chat renders $locale in ${dark ? 'dark' : 'light'} theme', (
        tester,
      ) async {
        await _mount(
          tester,
          locale: Locale(locale),
          dark: dark,
          reduceMotion: true,
        );
        await tester.tap(_robot);
        await tester.pumpAndSettle();
        final context = tester.element(_chat);
        expect(
          Theme.of(context).brightness,
          dark ? Brightness.dark : Brightness.light,
        );
        expect(
          Directionality.of(context),
          locale == 'ar' ? TextDirection.rtl : TextDirection.ltr,
        );
        expect(find.text(locale == 'ar' ? 'فجله' : 'Fagla'), findsOneWidget);
        expect(
          find.text(
            locale == 'ar'
                ? 'معاك فجله يا نجم، جعان ولا جاي تتمنظر؟ قول نفسك في إيه وأنا أظبطهولك!'
                : "Fagla here! Hungry or just showing up for the vibes? Tell me what you're craving, and I'll sort you out!",
          ),
          findsOneWidget,
        );
        expect(
          find.text(
            locale == 'ar'
                ? 'اسأل فجله عن الأكل أو الأوردر...'
                : 'Ask Fagla about food or your order...',
          ),
          findsOneWidget,
        );
        final send = find.ancestor(
          of: find.byIcon(Icons.send_rounded),
          matching: find.byType(IconButton),
        );
        expect(tester.widget<IconButton>(send).onPressed, isNull);
        expect(tester.takeException(), isNull);
      });
    }
  }

  testWidgets('composer remains visible above the keyboard on a small screen', (
    tester,
  ) async {
    await _mount(tester, locale: const Locale('ar'), reduceMotion: true);
    tester.view.physicalSize = const Size(320, 540);
    await tester.pumpAndSettle();
    await tester.tap(_robot);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'مسودة');
    tester.view.viewInsets = const FakeViewPadding(bottom: 280);
    await tester.pumpAndSettle();
    expect(
      tester.getRect(find.byType(TextField)).bottom,
      lessThanOrEqualTo(260),
    );
    expect(tester.takeException(), isNull);
  });
}
