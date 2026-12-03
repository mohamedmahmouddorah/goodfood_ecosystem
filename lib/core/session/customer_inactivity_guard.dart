import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'table_session_service.dart';
final GlobalKey<NavigatorState> customerNavigatorKey =
    GlobalKey<NavigatorState>();

/// Tracks only customer-facing routes; admin and staff screens are excluded.
class CustomerRouteObserver extends NavigatorObserver {
  static final ValueNotifier<bool> isCustomerFlow = ValueNotifier<bool>(false);

  static const _customerRoutes = <String>{
    '/customer_details',
    '/menu',
    '/cart',
    '/checkout',
    '/order_confirmed',
    '/orders',
  };

  bool _isCustomerRoute(Route<dynamic>? route) {
    final name = route?.settings.name;
    return name != null && _customerRoutes.contains(name);
  }

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    super.didPush(route, previousRoute);
    if (_isCustomerRoute(route)) {
      isCustomerFlow.value = true;
    } else if (route.settings.name != null) {
      isCustomerFlow.value = false;
    }
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    super.didPop(route, previousRoute);
    if (previousRoute != null) {
      if (previousRoute.settings.name != null) {
        isCustomerFlow.value = _isCustomerRoute(previousRoute);
      }
      // An unnamed page (for example, a feedback page) inherits the
      // customer-flow state from the named page underneath it.
    } else {
      isCustomerFlow.value = false;
    }
  }

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    super.didReplace(newRoute: newRoute, oldRoute: oldRoute);
    if (newRoute?.settings.name != null) {
      isCustomerFlow.value = _isCustomerRoute(newRoute);
    }
  }
}

/// Routes pointer and keyboard activity to the single Firestore-backed
/// TableSessionService. There is intentionally no second, local idle timer.
class CustomerInactivityGuard extends StatefulWidget {
  const CustomerInactivityGuard({super.key, required this.child});

  final Widget child;

  @override
  State<CustomerInactivityGuard> createState() =>
      _CustomerInactivityGuardState();
}

class _CustomerInactivityGuardState extends State<CustomerInactivityGuard>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    TableSessionService.instance.configure(customerNavigatorKey);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed &&
        CustomerRouteObserver.isCustomerFlow.value) {
      TableSessionService.instance.registerActivity();
    }
  }

  void _handlePointerEvent(PointerEvent event) {
    if (!CustomerRouteObserver.isCustomerFlow.value) return;
    if (event is PointerDownEvent || event is PointerSignalEvent) {
      TableSessionService.instance.registerActivity();
    }
  }

  KeyEventResult _handleKeyEvent(FocusNode node, KeyEvent event) {
    if (event is KeyDownEvent &&
        CustomerRouteObserver.isCustomerFlow.value) {
      TableSessionService.instance.registerActivity();
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    return Focus(
      onKeyEvent: _handleKeyEvent,
      child: Listener(
        behavior: HitTestBehavior.translucent,
        onPointerDown: _handlePointerEvent,
        onPointerSignal: _handlePointerEvent,
        child: widget.child,
      ),
    );
  }
}
