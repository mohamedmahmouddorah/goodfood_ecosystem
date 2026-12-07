import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/localization/goodfood_localizations.dart';
import '../customer_order_management/data/models/order_item_model.dart';
import '../customer_order_management/presentation/view_model/cart_cubit.dart';
import '../customer_order_management/presentation/view_model/cart_state.dart';
import '../menu/data/models/meal_model.dart';
import '../menu/data/repositories/menu_repository.dart';
import '../menu/presentation/view/meal_details_screen.dart';
import '../menu/presentation/widgets/meal_customization_picker.dart';
import '../orders/presentation/navigation/customer_orders_navigation.dart';
import '../orders/presentation/view/customer_order_details_screen.dart';
import '../orders/presentation/view_models/orders_cubit.dart';
import '../orders/presentation/view_models/orders_state.dart';
import 'chef_chat_cubit.dart';
import 'chef_meal_carousel.dart';
import 'chef_menu_assistant.dart';
import 'chef_order_assistant.dart';
import 'chef_order_card.dart';
import 'chef_quick_replies.dart';
import 'chef_robot_avatar.dart';
import 'chef_session_cache.dart';

class ChefChatScreen extends StatefulWidget {
  const ChefChatScreen({
    super.key,
    required this.repository,
    required this.cart,
    this.loadOrders,
    this.sessionCache,
  });

  final MenuRepository repository;
  final CartCubit? cart;
  final OrdersLoader? loadOrders;
  final ChefSessionCache? sessionCache;

  @override
  State<ChefChatScreen> createState() => _ChefChatScreenState();
}

class _ChefChatScreenState extends State<ChefChatScreen> {
  final _input = TextEditingController();
  final _scroll = ScrollController();
  final _messenger = GlobalKey<ScaffoldMessengerState>();
  late final _chat = ChefChatCubit(
    widget.repository,
    loadOrders: widget.loadOrders,
    sessionCache: widget.sessionCache,
  );
  bool _adding = false;
  bool _orderRouteOpen = false;
  ChefRobotMood? _reaction;
  Timer? _reactionTimer;
  ChefQuickReply? _lastQuickReply;
  Timer? _quickTimer;
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onResume: _chat.refreshSession);
    if (_chat.state.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _scroll.hasClients) {
          _scroll.jumpTo(_scroll.position.maxScrollExtent);
        }
      });
    }
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _reactionTimer?.cancel();
    _quickTimer?.cancel();
    _input.dispose();
    _scroll.dispose();
    _chat.close();
    super.dispose();
  }

  void _send() {
    if (_chat.send(_input.text)) _input.clear();
  }

  void _quickReply(ChefQuickReply reply) {
    _chat.refreshSession();
    if (_chat.isLoading || _lastQuickReply == reply) return;
    final turn = _chat.state.lastOrNull;
    final suggestions = _suggestions(turn, _chat.orders.state);
    if (!suggestions.contains(reply)) return;
    _lastQuickReply = reply;
    _quickTimer?.cancel();
    _quickTimer = Timer(
      const Duration(milliseconds: 400),
      () => _lastQuickReply = null,
    );
    switch (reply) {
      case ChefQuickReply.orders:
        unawaited(_openMyOrders());
      case ChefQuickReply.mealDetails:
      case ChefQuickReply.addMeal:
        final meal = turn?.reply?.meals.firstOrNull;
        if (meal == null) return;
        final budget = turn?.reply?.budget;
        unawaited(
          reply == ChefQuickReply.mealDetails
              ? _openMealDetails(meal, budget)
              : _add(meal, budget),
        );
      case ChefQuickReply.retry:
        if (turn?.canRetry ?? false) {
          _chat.retry();
        } else {
          _chat.send(
            ChefQuickReply.menu.request,
            display: context.tr(reply.label),
          );
        }
      default:
        _chat.send(reply.request, display: context.tr(reply.label));
    }
  }

  List<ChefQuickReply> _suggestions(ChefChatTurn? turn, OrdersState orders) =>
      ChefQuickReply.forChat(
        _chat.guidedStep,
        turn,
        ordersAvailable:
            orders is OrdersLoadedState && orders.orders.isNotEmpty,
        cartAvailable: widget.cart?.isClosed == false,
        categorySelected: _chat.foodContext.categories.isNotEmpty,
      );

  void _react(ChefRobotMood mood) {
    _reactionTimer?.cancel();
    setState(() => _reaction = mood);
    _reactionTimer = Timer(const Duration(milliseconds: 550), () {
      if (mounted) setState(() => _reaction = null);
    });
  }

  void _showFeedback(String message, {bool success = false}) {
    _react(success ? ChefRobotMood.celebrating : ChefRobotMood.calm);
    _messenger.currentState
      ?..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: AppText(message)));
  }

  Future<void> _add(
    MealModel recommendation,
    double? budget, {
    MealSelection? chosen,
  }) async {
    if (_adding) return;
    final cart = widget.cart;
    if (cart == null || cart.isClosed) {
      _showFeedback('Open the menu to use your cart.');
      return;
    }
    if (cart.state is AddToCartLoadingState) {
      _showFeedback('Your cart is updating. Please try again in a moment.');
      return;
    }
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _adding = true);
    try {
      MealModel? current = await _chat.confirmedMeal(recommendation.id);
      if (!mounted) return;
      if (current == null) {
        _showFeedback('This meal is no longer available.');
        return;
      }
      final effectiveMeal = mealWithDefaultChoices(current);
      if (current.name != recommendation.name ||
          current.description != recommendation.description ||
          current.category != recommendation.category ||
          effectiveMeal.price != recommendation.price ||
          ChefMenuAssistant.minimumPrice(current) !=
              ChefMenuAssistant.minimumPrice(recommendation)) {
        _showFeedback('The menu changed. Ask me for fresh recommendations.');
        return;
      }
      final MealSelection selection;
      if (chosen != null) {
        selection = chosen;
      } else if (effectiveMeal.customizationGroups.isEmpty) {
        selection = MealSelection(const {}, effectiveMeal.price);
      } else {
        final picked = await showMealCustomizationSheet(
          context,
          effectiveMeal,
          translate: GoodFoodLocalizations.of(context).text,
          allowSelection: (selection) =>
              ChefMenuAssistant.selectedPrice(
                effectiveMeal,
                selection.options,
              ) !=
              null,
        );
        if (!mounted || picked == null) return;
        selection = picked;
        current = await _chat.confirmedMeal(recommendation.id);
        if (!mounted) return;
        if (current == null) {
          _showFeedback('This meal is no longer available.');
          return;
        }
      }
      final price = ChefMenuAssistant.selectedPrice(current, selection.options);
      if (price == null || (price - selection.price).abs() > 1e-8) {
        _showFeedback(
          'The meal options or price changed. Please choose again.',
        );
        return;
      }
      if (cart.isClosed || cart.state is AddToCartLoadingState) {
        _showFeedback('Your cart is updating. Please try again in a moment.');
        return;
      }
      final item = OrderItemModel(
        mealId: current.id,
        mealName: current.name,
        mealImage: current.imageUrl,
        quantity: 1,
        unitPrice: price,
        selectedOptions: selection.options,
      );
      final cartPrice = cart.repo.searchItem(item.cartKey)?.unitPrice ?? price;
      if (budget != null &&
          (ChefMenuAssistant.exceedsBudget(price, budget) ||
              ChefMenuAssistant.exceedsBudget(cartPrice, budget))) {
        _showFeedback(
          'Those options go over your meal budget. Try a different selection.',
        );
        return;
      }
      if ((cartPrice - price).abs() > 1e-8) {
        _showFeedback(
          'This meal has a different price in your cart. Review it there first.',
        );
        return;
      }
      await cart.addToCart(
        current,
        selectedOptions: selection.options,
        selectedPrice: price,
      );
      if (!mounted) return;
      final state = cart.state;
      final success =
          state is AddToCartSuccessState && state.item.cartKey == item.cartKey;
      _showFeedback(
        success
            ? 'Added to your cart.'
            : 'Couldn’t add the meal to your cart. Please try again.',
        success: success,
      );
    } catch (_) {
      if (!mounted) return;
      _showFeedback(
        'Couldn’t verify the meal or update your cart. Please try again.',
      );
    } finally {
      if (mounted) setState(() => _adding = false);
    }
  }

  Future<void> _openMealDetails(MealModel meal, double? budget) async {
    if (_adding || _orderRouteOpen) return;
    _orderRouteOpen = true;
    FocusManager.instance.primaryFocus?.unfocus();
    try {
      final selection = await Navigator.of(context).push<MealSelection>(
        MaterialPageRoute(
          builder: (detailsContext) => MealDetailsScreen(
            meal: meal,
            onAdd: (selection) => Navigator.of(detailsContext).pop(selection),
          ),
        ),
      );
      if (mounted && selection != null) {
        await _add(meal, budget, chosen: selection);
      }
    } finally {
      _orderRouteOpen = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final accent = dark ? const Color(0xFF8BE5BB) : const Color(0xFF17684E);
    final bubble = dark ? const Color(0xFF173B33) : const Color(0xFFEAF7F0);
    final bubbleText = dark ? const Color(0xFFE5FFF2) : const Color(0xFF12392C);
    return ScaffoldMessenger(
      key: _messenger,
      child: Scaffold(
        backgroundColor: colors.surface,
        appBar: AppBar(
          backgroundColor: colors.surface,
          surfaceTintColor: Colors.transparent,
          toolbarHeight: 76,
          titleSpacing: 0,
          title: Row(
            children: [
              BlocBuilder<ChefChatCubit, List<ChefChatTurn>>(
                bloc: _chat,
                builder: (context, turns) =>
                    BlocBuilder<OrdersCubit, OrdersState>(
                      bloc: _chat.orders,
                      builder: (context, orders) {
                        final orderTurn = turns.lastOrNull?.orderQuery != null;
                        final mood =
                            _chat.isLoading ||
                                orderTurn && orders is OrdersLoadingState
                            ? ChefRobotMood.thinking
                            : orderTurn && orders is OrdersErrorState
                            ? ChefRobotMood.calm
                            : ChefRobotMood.idle;
                        return ChefRobotAvatar(
                          size: 44,
                          mood: mood == ChefRobotMood.thinking
                              ? mood
                              : (_reaction ?? mood),
                        );
                      },
                    ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AppText(
                      'Fagla',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    AppText(
                      'Your chef at the table',
                      style: theme.textTheme.bodySmall?.copyWith(color: accent),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 16),
            ],
          ),
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(1),
            child: Divider(height: 1, color: colors.outlineVariant),
          ),
        ),
        body: SafeArea(
          top: false,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: Column(
                children: [
                  Expanded(
                    child: BlocConsumer<ChefChatCubit, List<ChefChatTurn>>(
                      bloc: _chat,
                      listener: (context, _) {
                        final turn = _chat.state.lastOrNull;
                        if (turn?.reply?.meals.isNotEmpty ?? false) {
                          _react(ChefRobotMood.recommending);
                        } else if (turn?.canRetry ?? false) {
                          _react(ChefRobotMood.calm);
                        }
                        WidgetsBinding.instance.addPostFrameCallback((_) {
                          if (!mounted || !_scroll.hasClients) return;
                          final bottom = _scroll.position.maxScrollExtent;
                          if (MediaQuery.disableAnimationsOf(context)) {
                            _scroll.jumpTo(bottom);
                          } else {
                            _scroll.animateTo(
                              bottom,
                              duration: const Duration(milliseconds: 240),
                              curve: Curves.easeOut,
                            );
                          }
                        });
                      },
                      builder: (context, turns) =>
                          BlocBuilder<OrdersCubit, OrdersState>(
                            bloc: _chat.orders,
                            builder: (context, ordersState) => ListView(
                              controller: _scroll,
                              padding: const EdgeInsetsDirectional.fromSTEB(
                                16,
                                18,
                                16,
                                14,
                              ),
                              children: [
                                _messageBubble(
                                  context,
                                  const AppText(
                                    "Fagla here! Hungry or just showing up for the vibes? Tell me what you're craving, and I'll sort you out!",
                                  ),
                                  bubble,
                                  bubbleText,
                                  accent,
                                ),
                                for (final (index, turn) in turns.indexed)
                                  Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      if (turn.request.isNotEmpty) ...[
                                        const SizedBox(height: 14),
                                        _messageBubble(
                                          context,
                                          Text(turn.request),
                                          colors.surfaceContainerHighest,
                                          colors.onSurface,
                                          accent,
                                          fromCustomer: true,
                                        ),
                                      ],
                                      const SizedBox(height: 8),
                                      if (turn.orderQuery case final query?)
                                        ..._orderReply(
                                          query,
                                          ordersState,
                                          (content) => _messageBubble(
                                            context,
                                            content,
                                            bubble,
                                            bubbleText,
                                            accent,
                                          ),
                                          accent,
                                        )
                                      else
                                        _messageBubble(
                                          context,
                                          _replyContent(
                                            turn,
                                            canRetry: index == turns.length - 1,
                                          ),
                                          bubble,
                                          bubbleText,
                                          accent,
                                        ),
                                      if (turn.reply case final reply?
                                          when reply.meals.isNotEmpty) ...[
                                        const SizedBox(height: 8),
                                        if ((turn.foodRequest?.partySize ?? 1) >
                                            1)
                                          for (final meal in reply.meals)
                                            _groupPrice(
                                              meal,
                                              turn.foodRequest!.partySize,
                                            ),
                                        ChefMealCarousel(
                                          scrollKey: PageStorageKey(
                                            'fagla-meals-$index',
                                          ),
                                          meals: reply.meals,
                                          cached: turn.cached,
                                          accent: accent,
                                          onAdd: _adding
                                              ? null
                                              : (meal) =>
                                                    _add(meal, reply.budget),
                                          onDetails: (meal) => _openMealDetails(
                                            meal,
                                            reply.budget,
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                              ],
                            ),
                          ),
                    ),
                  ),
                  if (MediaQuery.sizeOf(context).height -
                          MediaQuery.viewInsetsOf(context).bottom >=
                      290)
                    BlocBuilder<ChefChatCubit, List<ChefChatTurn>>(
                      bloc: _chat,
                      builder: (context, turns) =>
                          BlocBuilder<OrdersCubit, OrdersState>(
                            bloc: _chat.orders,
                            builder: (context, state) => ChefQuickReplies(
                              replies: _suggestions(turns.lastOrNull, state),
                              onTap: _chat.isLoading ? null : _quickReply,
                            ),
                          ),
                    ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 6, 16, 12),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _input,
                            minLines: 1,
                            maxLines: 3,
                            keyboardType: TextInputType.multiline,
                            textInputAction: TextInputAction.send,
                            onSubmitted: (_) => _send(),
                            textCapitalization: TextCapitalization.sentences,
                            decoration: InputDecoration(
                              hintText: context.tr(
                                'Ask Fagla about food or your order...',
                              ),
                              filled: true,
                              fillColor: colors.surfaceContainerLow,
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 12,
                              ),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(26),
                                borderSide: BorderSide(
                                  color: colors.outlineVariant,
                                ),
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(26),
                                borderSide: BorderSide(
                                  color: colors.outlineVariant,
                                ),
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(26),
                                borderSide: BorderSide(color: accent),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        BlocBuilder<ChefChatCubit, List<ChefChatTurn>>(
                          bloc: _chat,
                          builder: (context, _) => ValueListenableBuilder(
                            valueListenable: _input,
                            builder: (context, value, _) =>
                                IconButton.filledTonal(
                                  tooltip: context.tr('Send message'),
                                  onPressed:
                                      _chat.isLoading ||
                                          value.text.trim().isEmpty
                                      ? null
                                      : _send,
                                  icon: const Icon(Icons.send_rounded),
                                ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _groupPrice(MealModel meal, int count) => Padding(
    padding: const EdgeInsets.only(bottom: 4),
    child: Text(
      '${meal.name} · ${context.tr('Total for {0} items: {1}').replaceAll('{0}', '$count').replaceAll('{1}', (ChefMenuAssistant.minimumPrice(meal) * count).toStringAsFixed(2))}',
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      style: Theme.of(context).textTheme.bodySmall,
    ),
  );

  List<Widget> _orderReply(
    ChefOrderQuery query,
    OrdersState state,
    Widget Function(Widget) bubble,
    Color accent,
  ) {
    if (query.intent == ChefOrderIntent.cart) {
      return [
        bubble(
          const AppText(
            'You can check your cart in the menu, or tap Add to Cart on a meal card.',
          ),
        ),
      ];
    }
    if (query.intent == ChefOrderIntent.readOnly) {
      return [
        bubble(
          const AppText(
            'I can help you read your orders. Use My Orders for actions the restaurant allows.',
          ),
        ),
        _myOrdersButton(),
      ];
    }
    if (state is OrdersErrorState) {
      return [
        bubble(AppText(state.message)),
        Wrap(
          spacing: 8,
          children: [
            TextButton(
              onPressed: _chat.orders.load,
              child: const AppText('Retry'),
            ),
            _myOrdersButton(),
          ],
        ),
      ];
    }
    if (state is! OrdersLoadedState) {
      return [bubble(const AppText('Checking your orders…'))];
    }
    final result = _chat.orderResult(query, state.orders);
    return [
      bubble(AppText(result.message)),
      for (final order in result.orders)
        ChefOrderCard(
          order: order,
          accent: accent,
          showNotes: query.intent == ChefOrderIntent.notes,
          onSelect: result.choose
              ? () => _chat.selectOrder(query, order.docId)
              : null,
          onDetails: () => _openOrderDetails(order.docId),
        ),
      if (result.orders.isEmpty ||
          result.choose ||
          query.intent == ChefOrderIntent.history)
        _myOrdersButton(),
    ];
  }

  Widget _myOrdersButton() => Align(
    alignment: AlignmentDirectional.centerStart,
    child: TextButton(
      onPressed: _openMyOrders,
      child: const AppText('Open My Orders'),
    ),
  );

  Future<void> _openMyOrders() async {
    if (_orderRouteOpen) return;
    _orderRouteOpen = true;
    try {
      FocusManager.instance.primaryFocus?.unfocus();
      await openCustomerOrders<void>(context);
    } catch (_) {
      if (mounted) {
        _showFeedback('I couldn’t open that screen. Try My Orders again.');
      }
    } finally {
      _orderRouteOpen = false;
    }
  }

  Future<void> _openOrderDetails(String id) async {
    if (_orderRouteOpen) return;
    if (!_chat.focusOrder(id)) {
      _showFeedback('This order is unavailable.');
      return;
    }
    _orderRouteOpen = true;
    try {
      FocusManager.instance.primaryFocus?.unfocus();
      await Navigator.of(context).push<void>(
        MaterialPageRoute(
          builder: (_) => BlocProvider.value(
            value: _chat.orders,
            child: CustomerOrderDetailsScreen(orderId: id),
          ),
        ),
      );
    } catch (_) {
      if (mounted) {
        _showFeedback('I couldn’t open that screen. Try My Orders again.');
      }
    } finally {
      _orderRouteOpen = false;
    }
  }

  Widget _replyContent(ChefChatTurn turn, {required bool canRetry}) {
    final reply = turn.reply;
    if (reply == null) {
      return const Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox.square(
            dimension: 14,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
          SizedBox(width: 9),
          Flexible(child: AppText('Checking the menu…')),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        AppText(reply.message),
        if (reply.menuCategories.isNotEmpty) ...[
          const SizedBox(height: 6),
          Wrap(
            spacing: 10,
            runSpacing: 4,
            children: [
              for (final category in reply.menuCategories)
                AppText(category.label),
            ],
          ),
        ],
        if (turn.cached) ...[
          const SizedBox(height: 6),
          const AppText(
            'Showing saved menu information. Current availability hasn’t been confirmed.',
          ),
        ],
        if (reply.ingredientCaution) ...[
          const SizedBox(height: 6),
          const AppText(
            'Ingredient information may be incomplete. Please confirm with the restaurant.',
          ),
        ],
        if (reply.currencyCaution) ...[
          const SizedBox(height: 6),
          const AppText(
            'I matched the amount to menu prices without currency conversion.',
          ),
        ],
        if (turn.canRetry && canRetry)
          TextButton(onPressed: _chat.retry, child: const AppText('Retry')),
      ],
    );
  }

  Widget _messageBubble(
    BuildContext context,
    Widget content,
    Color background,
    Color foreground,
    Color accent, {
    bool fromCustomer = false,
  }) => LayoutBuilder(
    builder: (context, constraints) => Align(
      alignment: fromCustomer
          ? AlignmentDirectional.topEnd
          : AlignmentDirectional.topStart,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: constraints.maxWidth * (fromCustomer ? .84 : .96),
        ),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: background,
            border: Border.all(color: accent.withValues(alpha: .22)),
            borderRadius: BorderRadiusDirectional.only(
              topStart: Radius.circular(fromCustomer ? 22 : 6),
              topEnd: Radius.circular(fromCustomer ? 6 : 22),
              bottomStart: const Radius.circular(22),
              bottomEnd: const Radius.circular(22),
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 11),
            child: DefaultTextStyle.merge(
              style: Theme.of(
                context,
              ).textTheme.bodyMedium?.copyWith(color: foreground, height: 1.5),
              child: content,
            ),
          ),
        ),
      ),
    ),
  );
}
