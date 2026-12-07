import 'dart:async';

import 'package:flutter/foundation.dart';

import '../customer_order_management/data/models/order_model.dart';
import '../orders/presentation/view_models/orders_cubit.dart';

/// Narrows the existing authorized order stream to the identity that opened
/// this conversation. User input never reaches the loader.
class ChefOrderScope {
  ChefOrderScope({
    required this.customerId,
    required this.sessionId,
    required this.owned,
    required this.guest,
    required this.isCurrent,
    required this.loadOrders,
    required this.watchIdentity,
    required this.sessionChanges,
  });

  final String? customerId;
  final String? sessionId;
  final bool owned;
  final bool guest;
  final bool Function() isCurrent;
  final OrdersLoader loadOrders;
  final Stream<Object?> Function() watchIdentity;
  final Listenable sessionChanges;
  bool _revoked = false;

  bool get _authorized =>
      !_revoked &&
      isCurrent() &&
      (!owned || customerId != null) &&
      (owned && !guest || sessionId != null);

  bool _contains(OrderModel order) =>
      order.docId.isNotEmpty &&
      (order.customerId == customerId || !owned && order.customerId == null) &&
      (owned && !guest ||
          order.sessionId == null ||
          order.sessionId == sessionId);

  Stream<List<OrderModel>> watch() => Stream.multi((output) {
    if (!_authorized) {
      output.addSync(const <OrderModel>[]);
      output.closeSync();
      return;
    }
    StreamSubscription<List<OrderModel>>? orders;
    StreamSubscription<Object?>? identity;
    Timer? initialRead;
    var listening = true;
    bool? latestHasOrders;
    late final VoidCallback checkScope;

    void release() {
      if (!listening) return;
      listening = false;
      sessionChanges.removeListener(checkScope);
      initialRead?.cancel();
      unawaited(identity?.cancel());
      unawaited(orders?.cancel());
    }

    void fail(Object error, StackTrace stack) {
      if (!listening) return;
      output.addErrorSync(error, stack);
      output.closeSync();
      release();
    }

    checkScope = () {
      if (!listening || _authorized) return;
      _revoked = true;
      output.addSync(const <OrderModel>[]);
      output.closeSync();
      release();
    };

    output.onCancel = release;
    sessionChanges.addListener(checkScope);
    try {
      identity = watchIdentity().listen(
        (_) => checkScope(),
        onError: (Object error, StackTrace stack) {
          _revoked = true;
          fail(error, stack);
        },
      );
      if (!listening) {
        unawaited(identity.cancel());
        return;
      }
      initialRead = Timer(
        const Duration(seconds: 8),
        () => fail(
          TimeoutException('Customer orders did not load.'),
          StackTrace.current,
        ),
      );
      orders = loadOrders().listen(
        (records) {
          if (!listening) return;
          if (!_authorized) {
            checkScope();
            return;
          }
          initialRead?.cancel();
          final authorized = records.where(_contains).toList(growable: false);
          latestHasOrders = authorized.isNotEmpty;
          output.addSync(authorized);
        },
        onError: fail,
        onDone: () {
          if (!listening) return;
          if (latestHasOrders != false) {
            fail(
              StateError('Customer order updates stopped.'),
              StackTrace.current,
            );
            return;
          }
          output.closeSync();
          release();
        },
      );
      if (!listening) unawaited(orders.cancel());
      checkScope();
    } catch (error, stack) {
      fail(error, stack);
    }
  });
}
