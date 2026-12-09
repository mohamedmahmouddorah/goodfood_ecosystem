import 'package:goodfood_ecosystem/core/theme/light_colors.dart';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/firebase/firebase_environment.dart';
import '../../../../core/localization/goodfood_localizations.dart';
import '../../../customer_order_management/data/models/order_item_model.dart';
import '../../../customer_order_management/data/models/order_model.dart';
import '../../../customer_order_management/data/models/payment_model.dart';
import '../../../menu/presentation/widgets/meal_image.dart';
import '../view_models/orders_cubit.dart';
import '../view_models/orders_state.dart';
import '../widgets/delivery_confirmation_button.dart';
import '../widgets/order_cancellation_reason.dart';
import '../widgets/order_status_badge.dart';
import '../widgets/orders_palette.dart';
import '../../../notifications/data/models/app_notification.dart';
import '../../../notifications/data/services/notifications_service.dart';
import '../../../notifications/presentation/widgets/notification_bell_button.dart';

class CustomerOrderDetailsScreen extends StatelessWidget {
  const CustomerOrderDetailsScreen({
    super.key,
    required this.orderId,
    this.onRateMeal,
    this.customerIds,
    this.confirmDelivery,
  });

  final String orderId;
  final void Function(String orderId, String mealId)? onRateMeal;
  final Stream<String?>? customerIds;
  final Future<void> Function(String orderId)? confirmDelivery;

  @override
  Widget build(BuildContext context) => BlocBuilder<OrdersCubit, OrdersState>(
    builder: (context, state) {
      final order = state is OrdersLoadedState
          ? state.orders.where((order) => order.docId == orderId).firstOrNull
          : null;
      return Scaffold(
        backgroundColor: OrdersPalette.background.inTheme(
          context,
          LightColors.background,
        ),
        appBar: AppBar(
          backgroundColor: OrdersPalette.background.inTheme(
            context,
            LightColors.background,
          ),
          foregroundColor: AppColors.textWhite.inTheme(
            context,
            LightColors.text,
          ),
          title: const AppText('Order Details'),
          actions: const [NotificationBellButton(role: NotificationRole.customer)],
        ),
        body: SafeArea(
          child: StreamBuilder<String?>(
            stream: customerIds,
            builder: (context, snapshot) =>
                _orderBody(context, state, order, snapshot.data),
          ),
        ),
      );
    },
  );

  Widget _orderBody(
    BuildContext context,
    OrdersState state,
    OrderModel? order,
    String? customerId,
  ) {
    if (state is OrdersErrorState) {
      return Center(child: AppText(state.message));
    }
    if (state is! OrdersLoadedState) {
      return const Center(child: CircularProgressIndicator());
    }
    if (order == null) {
      return const Center(child: AppText('This order is unavailable.'));
    }
    final deliver = confirmDelivery;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 760),
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            _orderInfo(context, order),
            if (customerId != null && customerId == order.customerId)
              StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
                stream: FirebaseEnvironment.store
                    .collection('orders')
                    .doc(order.docId)
                    .snapshots(),
                builder: (context, paymentSnapshot) {
                  final paid = paymentSnapshot.data?.data()?['payment_status'] == 'paid';
                  if (paid) return const SizedBox.shrink();
                  return Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: SizedBox(
                      height: 50,
                      child: FilledButton.icon(
                        onPressed: paymentSnapshot.connectionState == ConnectionState.waiting
                            ? null
                            : () async {
                                try {
                                  if (FirebaseEnvironment.auth.currentUser?.uid !=
                                      order.customerId) {
                                    throw StateError('Customer identity mismatch');
                                  }
                                  await FirebaseEnvironment.store
                                      .collection('orders')
                                      .doc(order.docId)
                                      .update({
                                    'payment_data': {
                                      'payment_method': PaymentMethod.cash.name,
                                      'payment_date': FieldValue.serverTimestamp(),
                                    },
                                    'payment_status': 'paid',
                                  });
                                  // This screen has its own Pay Now flow and
                                  // does not pass through CustomerOrderCubit.
                                  // Notify staff only after Firestore confirms
                                  // the paid status; the service deduplicates
                                  // alerts by order ID.
                                  await NotificationsService(
                                    store: FirebaseEnvironment.store,
                                    auth: FirebaseEnvironment.auth,
                                  ).notifyNewOrder(order);
                                  if (context.mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(content: Text('Payment completed successfully')),
                                    );
                                  }
                                } catch (_) {
                                  if (context.mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(content: Text('Could not complete payment. Please try again.')),
                                    );
                                  }
                                }
                              },
                        icon: const Icon(Icons.payment_rounded),
                        label: const AppText('Pay Now'),
                        style: FilledButton.styleFrom(
                          backgroundColor: OrdersPalette.gold.inTheme(context, LightColors.gold),
                          foregroundColor: Colors.black,
                        ),
                      ),
                    ),
                  );
                },
              ),
            if (order.status == OrderStatus.ready &&
                deliver != null &&
                customerId != null &&
                customerId == order.customerId)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: DeliveryConfirmationButton(
                  confirm: () => deliver(order.docId),
                ),
              ),
            if (order.status == OrderStatus.canceled) ...[
              const SizedBox(height: 12),
              _card(
                context,
                child: OrderCancellationReason(
                  reason: order.cancellationReason,
                ),
              ),
            ],
            const SizedBox(height: 16),
            AppText(
              'Order Items',
              style: TextStyle(
                color: AppColors.textWhite.inTheme(context, LightColors.text),
                fontSize: 18,
                fontWeight: FontWeight.w700,
              ),
            ),
            ..._mealCards(context, order),
            if (order.status == OrderStatus.delivered &&
                onRateMeal != null) ...[
              const SizedBox(height: 18),
              SizedBox(
                height: 50,
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: OrdersPalette.gold.inTheme(
                      context,
                      LightColors.gold,
                    ),
                    foregroundColor: Colors.black.inTheme(
                      context,
                      LightColors.onGold,
                    ),
                  ),
                  onPressed: () => onRateMeal!(order.docId, ''),
                  icon: const Icon(Icons.star_rounded),
                  label: const AppText('Rate this order'),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  String _orderTitle(OrderModel order) {
    final title = order.dispId;
    if (title.isEmpty) return 'Order';
    return title.startsWith('#') ? title : '#$title';
  }

  Widget _orderInfo(BuildContext context, OrderModel order) {
    return _card(
      context,
      child: Wrap(
        spacing: 12,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          AppText(
            _orderTitle(order),
            style: TextStyle(
              color: AppColors.textWhite.inTheme(context, LightColors.text),
              fontSize: 19,
              fontWeight: FontWeight.w700,
            ),
          ),
          AppText(
            'Table ${order.tableNo}',
            style: TextStyle(
              color: OrdersPalette.muted.inTheme(
                context,
                LightColors.secondaryText,
              ),
            ),
          ),
          OrderStatusBadge(status: order.status),
        ],
      ),
    );
  }

  List<Widget> _mealCards(BuildContext context, OrderModel order) => [
    for (final meal in order.meals)
      Padding(
        padding: const EdgeInsets.only(top: 12),
        child: _mealCard(context, meal, showRate: false, onRate: null),
      ),
  ];

  Widget _mealCard(
    BuildContext context,
    OrderItemModel meal, {
    required bool showRate,
    required VoidCallback? onRate,
  }) {
    return _card(
      context,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: SizedBox.square(
              dimension: 56,
              child: MealImage(url: meal.mealImage, cacheWidth: 120),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  meal.mealName,
                  style: TextStyle(
                    color: AppColors.textWhite.inTheme(context, LightColors.text),
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (meal.optionsLabel.isNotEmpty) ...[
                  const SizedBox(height: 3),
                  Text(meal.optionsLabel, style: TextStyle(fontSize: 12, color: LightColors.secondaryText)),
                ],
                if (meal.specialNotes != null) ...[
                  const SizedBox(height: 3),
                  Text('Note: ${meal.specialNotes}', style: const TextStyle(fontSize: 12, color: Colors.orangeAccent)),
                ],
                const SizedBox(height: 4),
                AppText(
                  'Qty: ${meal.quantity}',
                  style: TextStyle(
                    color: OrdersPalette.muted.inTheme(
                      context,
                      LightColors.secondaryText,
                    ),
                  ),
                ),
                if (showRate) ...[
                  const SizedBox(height: 8),
                  OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: OrdersPalette.gold.inTheme(
                        context,
                        LightColors.goldText,
                      ),
                    ),
                    onPressed: onRate,
                    child: const AppText('Rate Meal'),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _card(BuildContext context, {required Widget child}) => Card(
    margin: EdgeInsets.zero,
    color: OrdersPalette.surface.inTheme(context, LightColors.surface),
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(20),
      side: BorderSide(
        color: OrdersPalette.border.inTheme(context, LightColors.border),
      ),
    ),
    child: Padding(padding: const EdgeInsets.all(16), child: child),
  );
}
