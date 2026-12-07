import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/localization/goodfood_localizations.dart';
import '../customer_order_management/presentation/view_model/cart_cubit.dart';
import '../menu/data/repositories/menu_repository.dart';
import '../orders/presentation/view_models/orders_cubit.dart';
import 'chef_chat_screen.dart';
import 'chef_session_cache.dart';
import 'chef_robot_avatar.dart';
import 'chef_steam.dart';

/// Marks an existing unnamed customer route without changing its name or
/// the behavior of observers that use named routes for session management.
class ChefBotCustomerRoute extends RouteSettings {
  const ChefBotCustomerRoute();
}

class ChefBotRouteObserver extends NavigatorObserver {
  static const _customerPages = {
    '/customer_details',
    '/menu',
    '/cart',
    '/checkout',
    '/order_confirmed',
    '/orders',
    '/customer_profile',
  };

  final topRoute = ValueNotifier<Route<dynamic>?>(null);
  final _carts = <Route<dynamic>, CartCubit>{};
  Route<dynamic>? _current;
  bool _disposed = false;

  @override
  void didChangeTop(Route<dynamic> topRoute, Route<dynamic>? previousTopRoute) {
    _current = topRoute;
    // The navigator can report its initial top route during layout/build.
    if (SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      SchedulerBinding.instance.addPostFrameCallback((_) {
        if (!_disposed) this.topRoute.value = _current;
      });
    } else {
      this.topRoute.value = topRoute;
    }
  }

  bool allowsRobot(Route<dynamic>? route) =>
      route is PageRoute &&
      (route.settings is ChefBotCustomerRoute ||
          _customerPages.contains(route.settings.name));

  CartCubit? _cartFor(Route<dynamic> route) =>
      _carts[route] ??
      _carts.entries
          .toList()
          .reversed
          .where((entry) => entry.key.isActive && !entry.value.isClosed)
          .firstOrNull
          ?.value;

  void dispose() {
    _disposed = true;
    topRoute.dispose();
  }
}

/// Exposes the cart the customer screen already owns to the chat route.
class ChefBotCartScope extends StatefulWidget {
  const ChefBotCartScope({super.key, required this.child});

  final Widget child;

  @override
  State<ChefBotCartScope> createState() => _ChefBotCartScopeState();
}

class _ChefBotCartScopeState extends State<ChefBotCartScope> {
  ChefBotRouteObserver? _observer;
  Route<dynamic>? _route;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final observer = context.read<ChefBotRouteObserver?>();
    final route = ModalRoute.of(context);
    if (_observer != observer || _route != route) {
      _observer?._carts.remove(_route);
      _observer = observer;
      _route = route;
    }
    if (observer != null && route != null) {
      observer._carts[route] = context.read<CartCubit>();
    }
  }

  @override
  void dispose() {
    _observer?._carts.remove(_route);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

class ChefBotOverlay extends StatefulWidget {
  const ChefBotOverlay({
    super.key,
    required this.routes,
    required this.repository,
    this.createOrderLoader,
    this.sessionCache,
    required this.child,
  });

  final ChefBotRouteObserver routes;
  final MenuRepository repository;
  final OrdersLoader Function()? createOrderLoader;
  final ChefSessionCache? sessionCache;
  final Widget child;

  @override
  State<ChefBotOverlay> createState() => _ChefBotOverlayState();
}

class _ChefBotOverlayState extends State<ChefBotOverlay>
    with SingleTickerProviderStateMixin {
  static const _size = 64.0;
  static const _steamHeight = 62.0;
  late final AnimationController _opening;
  Offset? _position;
  Offset? _dragOrigin;
  Offset? _fingerOrigin;
  bool _chatPending = false;
  bool _chatRouteOpen = false;

  @override
  void initState() {
    super.initState();
    _opening = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 420),
    );
  }

  @override
  void dispose() {
    _opening.dispose();
    super.dispose();
  }

  Future<void> _openChat(Route<dynamic> from) async {
    if (_chatPending) return;
    setState(() => _chatPending = true);
    final reduceMotion =
        MediaQuery.disableAnimationsOf(context) ||
        MediaQuery.accessibleNavigationOf(context);
    try {
      if (!reduceMotion) await _opening.forward(from: 0).orCancel;
      if (!mounted || widget.routes._current != from || !from.isCurrent) return;
      final duration = reduceMotion
          ? Duration.zero
          : const Duration(milliseconds: 220);
      final cart = widget.routes._cartFor(from);
      final loadOrders = widget.createOrderLoader?.call();
      setState(() => _chatRouteOpen = true);
      await from.navigator!.push<void>(
        PageRouteBuilder<void>(
          transitionDuration: duration,
          reverseTransitionDuration: duration,
          pageBuilder: (_, _, _) => ChefChatScreen(
            repository: widget.repository,
            cart: cart,
            loadOrders: loadOrders,
            sessionCache: widget.sessionCache,
          ),
          transitionsBuilder: (_, animation, _, child) {
            final eased = animation.drive(
              CurveTween(curve: Curves.easeOutCubic),
            );
            return FadeTransition(
              opacity: eased,
              child: SlideTransition(
                position: eased.drive(
                  Tween(begin: const Offset(0, .04), end: Offset.zero),
                ),
                child: child,
              ),
            );
          },
        ),
      );
    } on TickerCanceled {
      // The app removed the overlay while it was animating.
    } finally {
      if (mounted) {
        _opening.reset();
        setState(() {
          _chatPending = false;
          _chatRouteOpen = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      RepositoryProvider.value(value: widget.routes, child: widget.child),
      ValueListenableBuilder(
        valueListenable: widget.routes.topRoute,
        builder: (context, route, _) {
          if (_chatRouteOpen || !widget.routes.allowsRobot(route)) {
            return const SizedBox.shrink();
          }
          return LayoutBuilder(
            builder: (context, constraints) =>
                _buildRobot(context, constraints, route!),
          );
        },
      ),
    ],
  );

  Widget _buildRobot(
    BuildContext context,
    BoxConstraints constraints,
    Route<dynamic> route,
  ) {
    final safe = MediaQuery.viewPaddingOf(context);
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    final minX = safe.left + 12;
    final minY = safe.top + 72;
    final maxX = constraints.maxWidth - safe.right - 12 - _size;
    // Leave space for bottom navigation and full-width ordering actions.
    final maxY =
        constraints.maxHeight -
        math.max(safe.bottom + 104, keyboard + 12) -
        _size;
    if (maxX < minX || maxY < minY) return const SizedBox.shrink();

    Offset clamp(Offset p) =>
        Offset(p.dx.clamp(minX, maxX), p.dy.clamp(minY, maxY));
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    final position = clamp(_position ?? Offset(isRtl ? minX : maxX, maxY));

    return Stack(
      children: [
        if (_chatPending)
          Positioned(
            left: position.dx,
            top: position.dy - _steamHeight + 3,
            width: _size,
            height: _steamHeight,
            child: IgnorePointer(
              child: RepaintBoundary(
                child: CustomPaint(painter: ChefSteamPainter(_opening)),
              ),
            ),
          ),
        Positioned(
          left: position.dx,
          top: position.dy,
          child: AnimatedBuilder(
            animation: _opening,
            child: GestureDetector(
              dragStartBehavior: DragStartBehavior.down,
              onPanStart: _chatPending
                  ? null
                  : (details) {
                      _dragOrigin = position;
                      _fingerOrigin = details.globalPosition;
                    },
              onPanUpdate: _chatPending
                  ? null
                  : (details) {
                      final next =
                          _dragOrigin! +
                          details.globalPosition -
                          _fingerOrigin!;
                      setState(() => _position = clamp(next));
                    },
              child: Material(
                color: Colors.transparent,
                elevation: 6,
                shadowColor: const Color(0xAA07372B),
                shape: const CircleBorder(),
                child: Semantics(
                  button: true,
                  label: context.tr('Open Fagla'),
                  child: InkWell(
                    onTap: _chatPending ? null : () => _openChat(route),
                    customBorder: const CircleBorder(),
                    child: const ChefRobotAvatar(size: _size),
                  ),
                ),
              ),
            ),
            builder: (context, child) {
              final bounce = (_opening.value / .55).clamp(0.0, 1.0);
              return Transform.scale(
                scale: 1 + .11 * math.sin(math.pi * bounce),
                child: child,
              );
            },
          ),
        ),
      ],
    );
  }
}
