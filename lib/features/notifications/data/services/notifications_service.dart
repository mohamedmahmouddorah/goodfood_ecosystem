import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:goodfood_ecosystem/core/firebase/firebase_environment.dart';
import 'package:goodfood_ecosystem/features/customer_order_management/data/models/order_model.dart';
import 'package:goodfood_ecosystem/features/notifications/data/models/app_notification.dart';

/// Central service for writing and streaming in-app notifications.
///
/// Notifications are stored under `notifications` collection.
/// Each document is targeted by [targetRole] and optionally [targetUserId].
///
/// Roles:
/// - chef  → new pending orders
/// - admin → almost every lifecycle event + reviews
/// - customer → status updates on their own orders
class NotificationsService {
  NotificationsService({
    FirebaseFirestore? store,
    FirebaseAuth? auth,
  })  : _store = store ?? FirebaseEnvironment.store,
        _auth = auth ?? FirebaseEnvironment.auth;

  final FirebaseFirestore _store;
  final FirebaseAuth _auth;

  CollectionReference<Map<String, dynamic>> get _col =>
      _store.collection('notifications');

  // ─────────────────────────────────────────────
  // Write helpers
  // ─────────────────────────────────────────────

  /// Writes a notification once using a deterministic document ID.
  /// This prevents duplicate new-order alerts when more than one payment
  /// entry point reports the same order as paid.
  Future<void> _pushOnce({
    required String notificationId,
    required NotificationRole targetRole,
    String? targetUserId,
    required NotificationType type,
    required String title,
    required String body,
    String? orderId,
    String? orderDispId,
    Map<String, dynamic>? data,
  }) async {
    try {
      final ref = _col.doc(notificationId);
      await _store.runTransaction((transaction) async {
        final existing = await transaction.get(ref);
        if (existing.exists) return;
        transaction.set(ref, {
          'targetRole': targetRole.name,
          if (targetUserId != null && targetUserId.isNotEmpty)
            'targetUserId': targetUserId,
          'type': type.name,
          'title': title,
          'body': body,
          if (orderId != null) 'orderId': orderId,
          if (orderDispId != null) 'orderDispId': orderDispId,
          if (data != null) 'data': data,
          'createdAt': FieldValue.serverTimestamp(),
          'read': false,
        });
      });
    } catch (e, st) {
      if (kDebugMode) {
        debugPrint('NotificationsService._pushOnce failed: $e\n$st');
      }
    }
  }

  Future<void> _push({
    required NotificationRole targetRole,
    String? targetUserId,
    required NotificationType type,
    required String title,
    required String body,
    String? orderId,
    String? orderDispId,
    Map<String, dynamic>? data,
  }) async {
    try {
      await _col.add({
        'targetRole': targetRole.name,
        if (targetUserId != null && targetUserId.isNotEmpty)
          'targetUserId': targetUserId,
        'type': type.name,
        'title': title,
        'body': body,
        if (orderId != null) 'orderId': orderId,
        if (orderDispId != null) 'orderDispId': orderDispId,
        if (data != null) 'data': data,
        'createdAt': FieldValue.serverTimestamp(),
        'read': false,
      });
    } catch (e, st) {
      if (kDebugMode) {
        debugPrint('NotificationsService._push failed: $e\n$st');
      }
    }
  }

  /// Called when a customer places a new order.
  Future<void> notifyNewOrder(OrderModel order) async {
    // Defense in depth: never notify staff unless Firestore explicitly marks
    // this order paid. A non-null payment_data map is not proof of payment.
    final persisted = await _store.collection('orders').doc(order.docId).get();
    if (!persisted.exists || persisted.data()?['payment_status'] != 'paid') {
      return;
    }
    final disp = _disp(order);
    final table = order.tableNo;
    final items = order.meals.fold<int>(0, (s, m) => s + m.quantity);

    // Chefs: new order in the kitchen queue
    await _pushOnce(
      notificationId: 'new_order_${order.docId}_chef',
      targetRole: NotificationRole.chef,
      type: NotificationType.newOrder,
      title: 'New order $disp',
      body: 'Table $table · $items item${items == 1 ? '' : 's'} · \$${order.total.toStringAsFixed(2)}',
      orderId: order.docId,
      orderDispId: order.dispId,
    );

    // Admin: same event, also exactly once per order.
    await _pushOnce(
      notificationId: 'new_order_${order.docId}_admin',
      targetRole: NotificationRole.admin,
      type: NotificationType.newOrder,
      title: 'New order $disp',
      body: 'Table $table · $items item${items == 1 ? '' : 's'} · \$${order.total.toStringAsFixed(2)}',
      orderId: order.docId,
      orderDispId: order.dispId,
    );
  }

  /// Chef accepted the order → preparing.
  Future<void> notifyOrderAccepted(OrderModel order, {String? chefName}) async {
    final disp = _disp(order);
    final name = chefName ?? order.acceptedByChefName ?? 'Chef';

    // Customer
    if (order.customerId != null && order.customerId!.isNotEmpty) {
      await _push(
        targetRole: NotificationRole.customer,
        targetUserId: order.customerId,
        type: NotificationType.orderAccepted,
        title: 'Order $disp is being prepared',
        body: '$name accepted your order and started preparing it.',
        orderId: order.docId,
        orderDispId: order.dispId,
      );
    }

    // Admin
    await _push(
      targetRole: NotificationRole.admin,
      type: NotificationType.orderAccepted,
      title: 'Order $disp accepted',
      body: '$name is now preparing Table ${order.tableNo}.',
      orderId: order.docId,
      orderDispId: order.dispId,
    );
  }

  /// Chef marked the order ready.
  Future<void> notifyOrderReady(OrderModel order) async {
    final disp = _disp(order);

    if (order.customerId != null && order.customerId!.isNotEmpty) {
      await _push(
        targetRole: NotificationRole.customer,
        targetUserId: order.customerId,
        type: NotificationType.orderReady,
        title: 'Order $disp is ready!',
        body: 'Your order for Table ${order.tableNo} is ready to be served.',
        orderId: order.docId,
        orderDispId: order.dispId,
      );
    }

    await _push(
      targetRole: NotificationRole.admin,
      type: NotificationType.orderReady,
      title: 'Order $disp is ready',
      body: 'Table ${order.tableNo} is ready for delivery.',
      orderId: order.docId,
      orderDispId: order.dispId,
    );
  }

  /// Order delivered to the customer.
  Future<void> notifyOrderDelivered(OrderModel order) async {
    final disp = _disp(order);

    if (order.customerId != null && order.customerId!.isNotEmpty) {
      await _push(
        targetRole: NotificationRole.customer,
        targetUserId: order.customerId,
        type: NotificationType.orderDelivered,
        title: 'Order $disp delivered',
        body: 'Enjoy your meal! You can rate the order when you are ready.',
        orderId: order.docId,
        orderDispId: order.dispId,
      );
    }

    await _push(
      targetRole: NotificationRole.admin,
      type: NotificationType.orderDelivered,
      title: 'Order $disp delivered',
      body: 'Table ${order.tableNo} has been served.',
      orderId: order.docId,
      orderDispId: order.dispId,
    );
  }


  /// Sends one in-app reminder after one minute if the customer has not paid.
  /// The Firestore re-check prevents reminders for orders paid in the meantime.
  Future<void> scheduleUnpaidPaymentReminder(OrderModel order) async {
    final orderId = order.docId;
    final customerId = order.customerId;
    if (orderId.isEmpty || customerId == null || customerId.isEmpty) return;

    Future<void>.delayed(const Duration(minutes: 1), () async {
      try {
        final snapshot = await _store.collection('orders').doc(orderId).get();
        if (!snapshot.exists || snapshot.data()?['payment_status'] == 'paid') {
          return;
        }
        final status = snapshot.data()?['status']?.toString().toLowerCase();
        if (status == 'canceled' || status == 'cancelled') return;

        await _push(
          targetRole: NotificationRole.customer,
          targetUserId: customerId,
          type: NotificationType.paymentReminder,
          title: 'Payment reminder',
          body: 'Your order ${_disp(order)} is still unpaid. Tap Pay to complete it.',
          orderId: orderId,
          orderDispId: order.dispId,
        );
      } catch (e, st) {
        if (kDebugMode) {
          debugPrint('Unpaid payment reminder failed: $e\\n$st');
        }
      }
    });
  }

  /// Customer changed the payment method or completed payment details.
  Future<void> notifyPaymentUpdated(OrderModel order) async {
    final disp = _disp(order);
    await _push(
      targetRole: NotificationRole.admin,
      type: NotificationType.paymentUpdated,
      title: 'Payment updated for $disp',
      body: 'Table ${order.tableNo} updated payment details.',
      orderId: order.docId,
      orderDispId: order.dispId,
    );
  }

  /// Order canceled.
  Future<void> notifyOrderCanceled(OrderModel order, {String? reason}) async {
    final disp = _disp(order);
    final reasonText =
        (reason != null && reason.trim().isNotEmpty) ? ' Reason: $reason' : '';

    if (order.customerId != null && order.customerId!.isNotEmpty) {
      await _push(
        targetRole: NotificationRole.customer,
        targetUserId: order.customerId,
        type: NotificationType.orderCanceled,
        title: 'Order $disp canceled',
        body: 'Your order has been canceled.$reasonText',
        orderId: order.docId,
        orderDispId: order.dispId,
      );
    }

    // Notify assigned chef if any
    if (order.acceptedByChefId != null &&
        order.acceptedByChefId!.isNotEmpty) {
      await _push(
        targetRole: NotificationRole.chef,
        targetUserId: order.acceptedByChefId,
        type: NotificationType.orderCanceled,
        title: 'Order $disp canceled',
        body: 'The order you were preparing was canceled.$reasonText',
        orderId: order.docId,
        orderDispId: order.dispId,
      );
    }

    await _push(
      targetRole: NotificationRole.admin,
      type: NotificationType.orderCanceled,
      title: 'Order $disp canceled',
      body: 'Table ${order.tableNo}.$reasonText',
      orderId: order.docId,
      orderDispId: order.dispId,
    );
  }

  /// Customer submitted a review / feedback.
  Future<void> notifyNewReview({
    required String orderId,
    required String orderDispId,
    required int tableNo,
    required num rating,
    String? notes,
    String? chefId,
  }) async {
    final disp = orderDispId.isEmpty
        ? orderId
        : orderDispId.startsWith('#')
            ? orderDispId
            : '#$orderDispId';
    final stars = '★' * rating.round().clamp(1, 5);
    final bodyNotes =
        (notes != null && notes.trim().isNotEmpty) ? ' “${notes.trim()}”' : '';

    await _push(
      targetRole: NotificationRole.admin,
      type: NotificationType.newReview,
      title: 'New review $disp · $stars',
      body: 'Table $tableNo rated $rating/5.$bodyNotes',
      orderId: orderId,
      orderDispId: orderDispId,
      data: {'rating': rating, if (notes != null) 'notes': notes},
    );

    // Optional: notify the chef who prepared the order
    if (chefId != null && chefId.isNotEmpty) {
      await _push(
        targetRole: NotificationRole.chef,
        targetUserId: chefId,
        type: NotificationType.newReview,
        title: 'Customer review $disp · $stars',
        body: 'A customer rated an order you prepared $rating/5.$bodyNotes',
        orderId: orderId,
        orderDispId: orderDispId,
        data: {'rating': rating, if (notes != null) 'notes': notes},
      );
    }
  }

  // ─────────────────────────────────────────────
  // Streams
  // ─────────────────────────────────────────────

  /// Stream notifications for a role.
  /// For [customer] / [chef] pass [userId] to receive only personal ones
  /// (plus role-wide ones that have no targetUserId).
  Stream<List<AppNotification>> watch({
    required NotificationRole role,
    String? userId,
    int limit = 40,
  }) {
    // Do not apply a Firestore limit before sorting: document IDs are random,
    // so a newly-added notification could otherwise be excluded from the
    // snapshot and its arrival sound would never fire.
    Query<Map<String, dynamic>> q =
        _col.where('targetRole', isEqualTo: role.name);

    return q.snapshots().map((snap) {
      final list = snap.docs
          .map(AppNotification.fromDocument)
          .where((n) {
            // Role-wide (no target) OR targeted at this user
            if (n.targetUserId == null || n.targetUserId!.isEmpty) return true;
            if (userId == null || userId.isEmpty) return false;
            return n.targetUserId == userId;
          })
          .toList()
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return list.take(limit).toList();
    });
  }

  Stream<int> watchUnreadCount({
    required NotificationRole role,
    String? userId,
  }) {
    return watch(role: role, userId: userId, limit: 80).map(
      (list) => list.where((n) => !n.read).length,
    );
  }

  Future<void> markAsRead(String notificationId) async {
    if (notificationId.isEmpty) return;
    try {
      await _col.doc(notificationId).update({'read': true});
    } catch (e) {
      if (kDebugMode) debugPrint('markAsRead failed: $e');
    }
  }

  Future<void> markAllAsRead({
    required NotificationRole role,
    String? userId,
  }) async {
    try {
      final snap = await _col
          .where('targetRole', isEqualTo: role.name)
          .limit(200)
          .get();

      final batch = _store.batch();
      for (final doc in snap.docs) {
        final data = doc.data();
        final target = data['targetUserId'] as String?;
        final isUnread = data['read'] != true;
        final isForUser = target == null || target.isEmpty || target == userId;
        if (isUnread && isForUser) {
          batch.update(doc.reference, {'read': true});
        }
      }
      await batch.commit();
    } catch (e) {
      if (kDebugMode) debugPrint('markAllAsRead failed: $e');
    }
  }

  String? get currentUid => _auth.currentUser?.uid;

  String _disp(OrderModel order) {
    final id = order.dispId;
    if (id.isEmpty) return order.docId;
    return id.startsWith('#') ? id : '#$id';
  }
}
