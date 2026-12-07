import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../customer_order_management/data/models/order_model.dart';
import '../menu/data/models/meal_model.dart';
import '../menu/data/repositories/menu_repository.dart';
import '../menu/data/services/menu_remote_service.dart';
import '../orders/presentation/view_models/orders_cubit.dart';
import '../orders/presentation/view_models/orders_state.dart';
import 'chef_menu_assistant.dart';
import 'chef_order_assistant.dart';
import 'chef_food_context.dart';
import 'chef_guided_pick.dart';
import 'chef_voice.dart';
import 'chef_chat_snapshot.dart';
import 'chef_session_cache.dart';

class ChefChatTurn {
  const ChefChatTurn(
    this.request, {
    this.reply,
    this.cached = false,
    this.canRetry = false,
    this.orderQuery,
    this.foodRequest,
    this.categoryOutcome,
  });

  final String request;
  final ChefMenuReply? reply;
  final bool cached;
  final bool canRetry;
  final ChefOrderQuery? orderQuery;
  final ChefFoodRequest? foodRequest;
  final ChefMenuOutcome? categoryOutcome;
  bool get isLoading => reply == null && orderQuery == null;
}

class ChefChatCubit extends Cubit<List<ChefChatTurn>> {
  ChefChatCubit(
    this._menu, {
    OrdersLoader? loadOrders,
    this.recommendationProvider,
    ChefSessionCache? sessionCache,
    DateTime Function()? now,
  }) : orders = OrdersCubit(loadOrders: loadOrders ?? _noOrders),
       _sessionCache = sessionCache,
       _now = now ?? sessionCache?.now ?? DateTime.now,
       _owner = sessionCache?.owner,
       super(const []) {
    _orderUpdates = orders.stream.listen((state) {
      if (state is OrdersErrorState ||
          state is OrdersLoadedState && state.orders.isEmpty) {
        if (_pinnedOrders.isNotEmpty || _viewedOrderId != null) {
          _pinnedOrders.clear();
          _viewedOrderId = null;
          _orderContextActive = false;
        }
        return;
      }
      if (state is! OrdersLoadedState) return;
      if (!state.orders.any((order) => order.docId == _viewedOrderId)) {
        _viewedOrderId = null;
      }
      for (final turn in this.state) {
        final query = turn.orderQuery;
        if (query != null) _pin(query, state.orders);
      }
    });
    _restore();
  }

  static const _timeout = Duration(seconds: 8);
  static Stream<List<OrderModel>> _noOrders() => Stream.value(const []);
  final MenuRepository _menu;
  final ChefRecommendationProvider? recommendationProvider;
  final _assistant = const ChefMenuAssistant();
  final _voice = ChefVoice();
  final _pendingReads = <void Function()>{};
  final OrdersCubit orders;
  final _pinnedOrders = <ChefOrderQuery, String>{};
  late final StreamSubscription<OrdersState> _orderUpdates;
  String? _viewedOrderId;
  bool _orderContextActive = false;
  ChefFoodContext _foodContext = const ChefFoodContext();
  ChefGuidedStep? guidedStep;
  int? _partySize;
  int _lastRecommendationParty = 1;
  bool _letFaglaChoose = false;
  final ChefSessionCache? _sessionCache;
  final DateTime Function() _now;
  final String? _owner;
  DateTime? _startedAt;
  Timer? _expiry;
  int _generation = 0;

  DateTime? get startedAt => _startedAt;
  ChefFoodContext get foodContext => _foodContext;
  int? get partySize => _partySize;

  void _restore() {
    final data = _sessionCache?.read(_now());
    if (data == null) return;
    try {
      final turns =
          _sessionCache?.routeTurns ??
          (data['turns'] as List)
              .cast<Map<String, dynamic>>()
              .map(decodeChefTurn)
              .toList();
      final food = ChefFoodContext.fromJson(data['food']);
      final step = data['step'] as String?;
      guidedStep = step == null ? null : ChefGuidedStep.values.byName(step);
      _partySize = data['party'] as int?;
      _lastRecommendationParty = data['lastParty'] as int;
      _letFaglaChoose = data['choose'] as bool;
      _foodContext = food;
      final cache = _sessionCache!;
      _pinnedOrders.addAll(cache.routePins);
      _viewedOrderId = cache.viewedOrder;
      _orderContextActive = cache.orderContext;
      _startedAt = DateTime.fromMicrosecondsSinceEpoch(data['start'] as int);
      _scheduleExpiry();
      emit(turns);
      if (isLoading && turns.last.foodRequest != null) {
        unawaited(_answer(turns));
      }
      if (turns.any((turn) => turn.orderQuery?.needsOrders ?? false)) {
        unawaited(orders.load());
      }
    } catch (_) {
      _clearConversation();
    }
  }

  void _scheduleExpiry() {
    _expiry?.cancel();
    _expiry = Timer(
      _startedAt!.add(ChefSessionCache.duration).difference(_now()),
      () {
        refreshSession();
        if (_startedAt != null) _scheduleExpiry();
      },
    );
  }

  void refreshSession() {
    final start = _startedAt;
    if (start != null &&
        (_sessionCache?.owner != _owner ||
            _now().isBefore(start) ||
            !_now().isBefore(start.add(ChefSessionCache.duration)))) {
      _clearConversation();
    }
  }

  void _clearConversation() {
    _expiry?.cancel();
    _startedAt = null;
    _generation++;
    _foodContext = const ChefFoodContext();
    _partySize = null;
    guidedStep = null;
    _lastRecommendationParty = 1;
    _letFaglaChoose = false;
    _pinnedOrders.clear();
    _viewedOrderId = null;
    _orderContextActive = false;
    _voice.reset();
    if (_sessionCache?.owner == _owner) _sessionCache?.clear();
    emit(const []);
  }

  void _saveTurns(List<ChefChatTurn> turns) {
    final start = _startedAt;
    if (start != null && _owner != null) {
      _saveOrderNavigation(turns);
      _sessionCache?.save(_owner, {
        'start': start.microsecondsSinceEpoch,
        'food': _foodContext.toJson(),
        'party': _partySize,
        'step': guidedStep?.name,
        'lastParty': _lastRecommendationParty,
        'choose': _letFaglaChoose,
        'turns': [
          for (final turn in turns)
            if (turn.orderQuery == null) encodeChefTurn(turn),
        ],
      });
    }
    emit(turns);
  }

  void _saveOrderNavigation(List<ChefChatTurn> turns) {
    final cache = _sessionCache;
    if (cache == null || cache.owner != _owner || _startedAt == null) return;
    cache.routeTurns = turns;
    cache.routePins = Map.of(_pinnedOrders);
    cache.viewedOrder = _viewedOrderId;
    cache.orderContext = _orderContextActive;
  }

  bool get isLoading => state.isNotEmpty && state.last.isLoading;

  bool send(String input, {String? display}) {
    final request = input.trim();
    if (request.isEmpty || isClosed) return false;
    refreshSession();
    if (isLoading || _sessionCache?.owner != _owner) return false;
    if (_startedAt == null) {
      _startedAt = _now();
      _scheduleExpiry();
    }
    final label = display ?? request;
    if (request == 'Change my budget' ||
        const {'زود الميزانية', 'معايا ميزانية معينة'}.contains(request)) {
      guidedStep = ChefGuidedStep.budget;
      _reply(label, const ChefMenuReply('What’s the total meal budget?'));
      return true;
    }
    final starting = ChefGuidedPick.starts(request);
    final currentOrders = orders.state;
    final selected = currentOrders is OrdersLoadedState
        ? [
                _viewedOrderId,
                for (final turn in state.reversed)
                  if (turn.orderQuery case final query?) _pinnedOrders[query],
              ]
              .whereType<String>()
              .where(
                (id) => currentOrders.orders.any((order) => order.docId == id),
              )
              .firstOrNull
        : null;
    final parsed = starting
        ? null
        : ChefOrderQuery.parse(
            request,
            selectedId: _orderContextActive ? selected : null,
          );
    if (parsed != null) {
      final query = parsed.selectedId == null && selected != null
          ? ChefOrderQuery(
              parsed.intent,
              reference: parsed.reference,
              selectedId: selected,
            )
          : parsed;
      if (query.reference != null || query.intent == ChefOrderIntent.latest) {
        _viewedOrderId = null;
      }
      _addOrderTurn(label, query);
      return true;
    }
    _orderContextActive = false;
    final people = ChefGuidedPick.people(
      request,
      allowBare: guidedStep == ChefGuidedStep.people,
    );
    final onlyCount =
        people != null &&
        guidedStep == ChefGuidedStep.people &&
        ChefGuidedPick.isBareCount(request);
    final priorBudget = _foodContext.budget;
    final previousOutcome = state.lastOrNull?.reply?.outcome;
    final recoveryQuestion = const {
      ChefMenuOutcome.category,
      ChefMenuOutcome.preferences,
      ChefMenuOutcome.exhausted,
    }.contains(previousOutcome);
    final acceptsRecovery =
        recoveryQuestion && ChefGuidedPick.confirms(request);
    final widening =
        (ChefGuidedPick.chooses(request) || acceptsRecovery) &&
        guidedStep == null &&
        !starting;
    var plan = _assistant.prepare(
      starting || onlyCount
          ? ''
          : guidedStep == ChefGuidedStep.budget
          ? ChefGuidedPick.budgetInput(request)
          : request,
      _foodContext,
    );
    _foodContext = plan.preferences;
    if (plan.reset) {
      guidedStep = null;
      _letFaglaChoose = false;
      _partySize = null;
      _lastRecommendationParty = 1;
    }
    if ((guidedStep == ChefGuidedStep.preference || recoveryQuestion) &&
        ChefGuidedPick.declines(request)) {
      _reply(
        label,
        const ChefMenuReply('Which type of food would you prefer?'),
      );
      return true;
    }
    final choosing =
        ChefGuidedPick.chooses(request) ||
        acceptsRecovery ||
        guidedStep == ChefGuidedStep.preference &&
            ChefGuidedPick.confirms(request) ||
        starting &&
            (guidedStep == ChefGuidedStep.preference ||
                state.lastOrNull?.reply?.outcome != null ||
                _partySize != null && _foodContext.budget != null);
    final browsing = ChefMenuAssistant.browsesMenu(request);
    final soloBudget =
        plan.immediate?.message.startsWith('Got your budget.') ?? false;
    // Typed budget in a fresh conversation starts the guided sequence.
    if (!browsing &&
        (starting ||
            guidedStep != null ||
            people != null ||
            soloBudget ||
            choosing)) {
      _partySize = people ?? _partySize;
      _letFaglaChoose = _letFaglaChoose || choosing;
      if (choosing) {
        _foodContext = _foodContext.copyWith(categories: const {});
        plan = plan.forAlternatives(_foodContext);
      }
      final caution =
          plan.immediate?.message.startsWith('The menu cannot confirm') ??
          false;
      final invalidBudget =
          plan.immediate?.message.startsWith('What budget should') ?? false;
      if (caution || invalidBudget) {
        _reply(label, plan.immediate!);
        return true;
      }
      if (!widening &&
          (_foodContext.budget == null ||
              guidedStep == ChefGuidedStep.budget &&
                  _foodContext.budget == priorBudget &&
                  !_assistant.hasBudgetAmount(request))) {
        guidedStep = ChefGuidedStep.budget;
        _reply(
          label,
          ChefMenuReply(
            _partySize == null
                ? 'Let’s sort dinner. What’s the budget, and how many people are eating?'
                : 'What’s the total meal budget?',
          ),
        );
        return true;
      }
      if (_partySize == null && !widening) {
        guidedStep = ChefGuidedStep.people;
        _reply(
          label,
          const ChefMenuReply('Got the budget. How many people are eating?'),
        );
        return true;
      }
      if (!_foodContext.hasFoodPreferences && !_letFaglaChoose) {
        guidedStep = ChefGuidedStep.preference;
        _reply(
          label,
          const ChefMenuReply(
            'What do you fancy: burgers, pizza, or shall I pick?',
          ),
        );
        return true;
      }
      guidedStep = null;
      plan = plan.forParty(_partySize ?? _lastRecommendationParty);
    } else if (!browsing &&
        plan.immediate == null &&
        (_partySize != null || _lastRecommendationParty > 1) &&
        (plan.asksForMeals || plan.more)) {
      plan = plan.forParty(_partySize ?? _lastRecommendationParty);
    } else if (!_foodContext.hasFoodPreferences &&
        _foodContext.budget == null &&
        RegExp(
          r'^(?:انا )?(?:جعان|جوعان|هموت من الجوع|i.m hungry|hungry)[!؟?.]*$',
        ).hasMatch(ChefMenuAssistant.normalizeInput(request))) {
      _reply(label, const ChefMenuReply('What are you in the mood for?'));
      return true;
    }
    if (plan.immediate case final reply?) {
      _reply(label, reply);
    } else {
      _answer([...state, ChefChatTurn(label, foodRequest: plan)]);
    }
    return true;
  }

  void _reply(String request, ChefMenuReply reply) {
    _saveTurns([
      ...state,
      ChefChatTurn(
        request,
        reply: reply.withMessage(_voice.line(reply.message)),
      ),
    ]);
  }

  bool focusOrder(String id) {
    final current = orders.state;
    if (isClosed ||
        current is! OrdersLoadedState ||
        !current.orders.any((order) => order.docId == id)) {
      return false;
    }
    _viewedOrderId = id;
    _orderContextActive = true;
    return true;
  }

  void selectOrder(ChefOrderQuery query, String id) {
    if (isLoading || !focusOrder(id)) return;
    final intent = query.intent == ChefOrderIntent.latest
        ? ChefOrderIntent.details
        : query.intent;
    _addOrderTurn('', ChefOrderQuery(intent, selectedId: id));
  }

  void _addOrderTurn(String request, ChefOrderQuery query) {
    if (query.needsOrders) {
      _orderContextActive = true;
    }
    final current = orders.state;
    if (current is OrdersLoadedState) _pin(query, current.orders);
    _saveTurns([...state, ChefChatTurn(request, orderQuery: query)]);
    if (current is OrdersInitialState && query.needsOrders) {
      unawaited(orders.load());
    }
  }

  ChefOrderResult orderResult(ChefOrderQuery query, List<OrderModel> records) =>
      ChefOrderResult.resolve(query, records, pinnedId: _pinnedOrders[query]);

  void _pin(ChefOrderQuery query, List<OrderModel> records) {
    if (_pinnedOrders[query] != null ||
        query.intent == ChefOrderIntent.history ||
        query.intent == ChefOrderIntent.cart ||
        query.intent == ChefOrderIntent.readOnly) {
      return;
    }
    final result = orderResult(query, records);
    if (!result.choose && result.orders.length == 1) {
      _pinnedOrders[query] = result.orders.single.docId;
    }
  }

  void retry() {
    if (isClosed) return;
    refreshSession();
    if (state.isEmpty || !state.last.canRetry) return;
    final last = state.last;
    _answer([
      ...state.take(state.length - 1),
      ChefChatTurn(last.request, foodRequest: last.foodRequest),
    ]);
  }

  Future<void> _answer(List<ChefChatTurn> turns) async {
    final generation = _generation;
    _saveTurns(turns);
    final turn = turns.last;
    final plan = turn.foodRequest!;
    final menu = await _readMenu();
    if (!_canAnswer(generation)) return;
    final cached = menu != null && !_confirmed(menu);
    final previous = turns.length > 1 ? turns[turns.length - 2] : null;
    final categories = plan.preferences.categories;
    final previousPlan = previous?.foodRequest;
    final previousFailure =
        plan.more &&
            categories.isNotEmpty &&
            previousPlan != null &&
            _sameMealFilters(plan, previousPlan)
        ? previous?.categoryOutcome
        : null;
    var reply = menu == null
        ? const ChefMenuReply(
            'I couldn’t load the menu. Check your connection and try again.',
            outcome: ChefMenuOutcome.unavailable,
          )
        : previousFailure != null && menu.meals.any((meal) => meal.isAvailable)
        ? ChefMenuReply(
            'No new meals in that category.',
            outcome: previousFailure,
          )
        : _assistant.recommendPrepared(plan, menu.meals);
    final previousOutcome = previous?.reply?.outcome;
    ChefMenuOutcome? categoryOutcome;
    var recovered = false;
    var rankingPreferences = plan.preferences;
    if (menu != null && plan.asksForMeals) {
      final availableCategories = {
        for (final meal in menu.meals)
          if (meal.isAvailable && meal.id.isNotEmpty) meal.category,
      };
      final searched = {
        ..._foodContext.searchedCategories,
        ...(categories.isEmpty ? availableCategories : categories),
      };
      _foodContext = _foodContext.copyWith(searchedCategories: searched);
      if (categories.isNotEmpty &&
          reply.outcome != null &&
          reply.outcome != ChefMenuOutcome.empty) {
        categoryOutcome = reply.outcome;
        final others = availableCategories.difference(categories);
        if (others.isNotEmpty) {
          final alternatePreferences = _foodContext.copyWith(
            categories: others,
          );
          final alternative = _assistant.recommendPrepared(
            plan.forAlternatives(alternatePreferences),
            menu.meals,
          );
          _foodContext = _foodContext.copyWith(
            searchedCategories: {...searched, ...others},
          );
          if (alternative.meals.isNotEmpty) {
            recovered = true;
            rankingPreferences = alternatePreferences;
            reply = alternative;
          } else if (plan.more &&
              alternative.outcome == ChefMenuOutcome.exhausted) {
            reply = alternative;
          }
        }
      }
    }
    final provider = recommendationProvider;
    if (provider != null &&
        !cached &&
        plan.partySize == 1 &&
        reply.meals.length > 1 &&
        !plan.preferences.cheapest) {
      reply = await _rankRecommendations(provider, reply, rankingPreferences);
      if (!_canAnswer(generation)) return;
    }
    if (reply.meals.isNotEmpty) {
      _lastRecommendationParty = plan.partySize;
      _foodContext = _foodContext.withRecommendations(
        reply.meals.map((meal) => meal.id),
      );
    }
    final introduction = reply.meals.isEmpty
        ? reply.message
        : plan.partySize > 1
        ? 'Each pick is one item per person. The prices below include the minimum required options. Extras and checkout fees may change the total.'
        : plan.more && plan.preferences.displayedIds.isNotEmpty
        ? 'Here are some different options from the menu.'
        : reply.message;
    final message = recovered
        ? plan.partySize > 1
              ? 'I found options in other categories. $introduction'
              : 'I found options in other categories with the same preferences and budget.'
        : reply.outcome == previousOutcome &&
              const {
                ChefMenuOutcome.category,
                ChefMenuOutcome.budget,
                ChefMenuOutcome.preferences,
                ChefMenuOutcome.exhausted,
              }.contains(previousOutcome)
        ? 'There are no new matches. Try another category or change your budget.'
        : introduction;
    reply = reply.withMessage(_voice.line(message));
    _saveTurns([
      ...turns.take(turns.length - 1),
      ChefChatTurn(
        turn.request,
        reply: reply,
        cached: cached,
        canRetry: menu == null || cached,
        foodRequest: plan,
        categoryOutcome: categoryOutcome,
      ),
    ]);
  }

  bool _sameMealFilters(ChefFoodRequest current, ChefFoodRequest previous) {
    final a = current.preferences;
    final b = previous.preferences;
    return current.partySize == previous.partySize &&
        a.budget == b.budget &&
        a.spice == b.spice &&
        a.light == b.light &&
        setEquals(a.categories, b.categories) &&
        setEquals(a.wanted, b.wanted) &&
        setEquals(a.excluded, b.excluded);
  }

  bool _canAnswer(int generation) {
    if (isClosed) return false;
    refreshSession();
    return generation == _generation;
  }

  Future<ChefMenuReply> _rankRecommendations(
    ChefRecommendationProvider provider,
    ChefMenuReply local,
    ChefFoodContext preferences,
  ) async {
    final allowed = {for (final meal in local.meals) meal.id: meal};
    try {
      final proposed = await provider
          .rank(
            candidateIds: List.unmodifiable(allowed.keys),
            preferences: ChefFoodContext(
              categories: preferences.categories,
              budget: preferences.budget,
              wanted: preferences.wanted,
              excluded: preferences.excluded,
              spice: preferences.spice,
              light: preferences.light,
              cheapest: preferences.cheapest,
            ),
          )
          .timeout(const Duration(seconds: 2));
      if (proposed.length == allowed.length &&
          proposed.toSet().length == allowed.length &&
          proposed.every(allowed.containsKey)) {
        return ChefMenuReply(
          local.message,
          meals: List.unmodifiable(proposed.map((id) => allowed[id]!)),
          budget: local.budget,
          ingredientCaution: local.ingredientCaution,
          currencyCaution: local.currencyCaution,
        );
      }
    } catch (_) {
      // The already validated local ranking serves as the fallback.
    }
    return local;
  }

  Future<RemoteMealsSnapshot?> _readMenu() async {
    final snapshot = await _readSnapshot(allowCache: true);
    if (snapshot != null || isClosed) return snapshot;
    try {
      final meals = await _menu.readAvailableMealsFromCache().timeout(_timeout);
      if (meals != null && meals.isNotEmpty) {
        return RemoteMealsSnapshot(
          meals: meals,
          isFromCache: true,
          hasPendingWrites: false,
        );
      }
    } catch (_) {
      // The retry action can reconnect when the cache and live menu fail.
    }
    return null;
  }

  /// A cached recommendation is never enough to approve a cart mutation.
  Future<MealModel?> confirmedMeal(String id) async {
    final snapshot = await _readSnapshot(allowCache: false);
    if (snapshot == null) throw StateError('A confirmed menu is unavailable.');
    for (final meal in snapshot.meals) {
      if (meal.id == id && meal.isAvailable) return meal;
    }
    return null;
  }

  static bool _confirmed(RemoteMealsSnapshot snapshot) =>
      !snapshot.isFromCache && !snapshot.hasPendingWrites;

  Future<RemoteMealsSnapshot?> _readSnapshot({required bool allowCache}) {
    if (isClosed) return Future.value();
    final result = Completer<RemoteMealsSnapshot?>();
    RemoteMealsSnapshot? cached;
    StreamSubscription<RemoteMealsSnapshot>? subscription;
    late final Timer timer;
    late final void Function() cancel;

    void finish(RemoteMealsSnapshot? snapshot) {
      if (result.isCompleted) return;
      timer.cancel();
      _pendingReads.remove(cancel);
      final active = subscription;
      if (active != null) unawaited(active.cancel());
      result.complete(snapshot);
    }

    cancel = () => finish(null);
    _pendingReads.add(cancel);
    timer = Timer(_timeout, () => finish(cached));
    try {
      subscription = _menu.watchAvailableMeals().listen(
        (snapshot) {
          if (_confirmed(snapshot)) {
            finish(snapshot);
          } else if (allowCache &&
              snapshot.meals.any((meal) => meal.isAvailable)) {
            cached = snapshot;
          }
        },
        onError: (Object _) => finish(cached),
        onDone: () => finish(cached),
      );
      if (result.isCompleted) unawaited(subscription.cancel());
    } catch (_) {
      finish(cached);
    }
    return result.future;
  }

  @override
  Future<void> close() async {
    _expiry?.cancel();
    _saveOrderNavigation(state);
    if (_startedAt case final start?) {
      _sessionCache?.expireWhileClosed(start, _now);
    }
    for (final cancel in _pendingReads.toList()) {
      cancel();
    }
    await Future.wait([
      super.close(),
      _orderUpdates.cancel(),
      orders.close(),
      if (_sessionCache != null) _sessionCache.flush(),
    ]);
  }
}
