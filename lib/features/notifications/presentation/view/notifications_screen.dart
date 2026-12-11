import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:goodfood_ecosystem/core/localization/goodfood_localizations.dart';
import 'package:goodfood_ecosystem/core/theme/light_colors.dart';
import 'package:goodfood_ecosystem/core/firebase/firebase_environment.dart';
import 'package:goodfood_ecosystem/features/notifications/data/models/app_notification.dart';
import 'package:goodfood_ecosystem/features/notifications/data/services/notifications_service.dart';
import 'package:goodfood_ecosystem/features/notifications/presentation/cubit/notifications_cubit.dart';
import 'package:goodfood_ecosystem/features/notifications/presentation/widgets/notification_tile.dart';
import 'package:goodfood_ecosystem/features/orders/presentation/widgets/orders_palette.dart';
import 'package:goodfood_ecosystem/features/orders/data/repositories/customer_orders_repository.dart';
import 'package:goodfood_ecosystem/features/orders/presentation/view/customer_order_details_screen.dart';
import 'package:goodfood_ecosystem/features/orders/presentation/view_models/orders_cubit.dart';
import 'package:goodfood_ecosystem/features/admin/data/admin_repository.dart';
import 'package:goodfood_ecosystem/features/admin/presentation/view/admin_orders_view.dart';
import 'package:goodfood_ecosystem/features/admin/presentation/view/admin_dashboard.dart' show AdminFeedbackDetailsScreen;
import 'package:goodfood_ecosystem/features/admin/presentation/view_model/admin_orders_cubit.dart';
import 'package:goodfood_ecosystem/features/chef/data/repositories/chef_orders_repository.dart';
import 'package:goodfood_ecosystem/features/chef/presentation/view/chef_order_details_screen.dart';
import 'package:goodfood_ecosystem/features/chef/presentation/view_model/chef_orders_cubit.dart';

class NotificationsScreen extends StatelessWidget {
  const NotificationsScreen({
    super.key,
    required this.role,
    this.userId,
    this.title,
  });

  final NotificationRole role;
  final String? userId;
  final String? title;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => NotificationsCubit(
        service: NotificationsService(),
        role: role,
        userId: userId,
      ),
      child: _NotificationsView(
        title: title ?? 'Notifications',
        role: role,
      ),
    );
  }
}

class _NotificationsView extends StatelessWidget {
  const _NotificationsView({required this.title, required this.role});
  final String title;
  final NotificationRole role;


  Future<String?> _resolveOrderDocumentId(AppNotification notification) async {
    String? clean(dynamic value) {
      final result = value?.toString().trim();
      return result == null || result.isEmpty ? null : result;
    }

    final payload = notification.data ?? const <String, dynamic>{};
    final directId = clean(notification.orderId) ??
        clean(payload['orderId']) ??
        clean(payload['order_id']) ??
        clean(payload['orderDocId']) ??
        clean(payload['order_doc_id']);

    final store = FirebaseEnvironment.store;
    if (directId != null) {
      final direct = await store.collection('orders').doc(directId).get();
      if (direct.exists) return direct.id;
    }

    final displayId = clean(notification.orderDispId) ??
        clean(payload['orderDispId']) ??
        clean(payload['disp_id']) ??
        clean(payload['displayOrderId']);
    if (displayId == null) return null;

    final normalized = displayId.startsWith('#')
        ? displayId.substring(1)
        : displayId;
    final result = await store
        .collection('orders')
        .where('disp_id', isEqualTo: normalized)
        .limit(1)
        .get();
    return result.docs.isEmpty ? null : result.docs.first.id;
  }

  @override
  Widget build(BuildContext context) {
    final text = Colors.white.inTheme(context, LightColors.text);
    final muted = OrdersPalette.muted.inTheme(context, LightColors.secondaryText);
    final bg = OrdersPalette.background.inTheme(context, LightColors.background);

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        backgroundColor: bg,
        elevation: 0,
        title: AppText(
          title,
          style: TextStyle(
            color: text,
            fontSize: 18,
            fontWeight: FontWeight.w700,
          ),
        ),
        actions: [
          BlocBuilder<NotificationsCubit, NotificationsState>(
            builder: (context, state) {
              if (state.unreadCount == 0) return const SizedBox.shrink();
              return TextButton(
                onPressed: () =>
                    context.read<NotificationsCubit>().markAllAsRead(),
                child: Text(
                  'Mark all read',
                  style: TextStyle(color: OrdersPalette.gold.inTheme(
                    context,
                    LightColors.goldText,
                  )),
                ),
              );
            },
          ),
        ],
      ),
      body: BlocBuilder<NotificationsCubit, NotificationsState>(
        builder: (context, state) {
          if (state.loading) {
            return const Center(child: CircularProgressIndicator());
          }
          if (state.error != null) {
            return Center(
              child: Text(
                state.error!,
                style: TextStyle(color: muted),
                textAlign: TextAlign.center,
              ),
            );
          }
          if (state.items.isEmpty) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.notifications_none_rounded,
                    size: 48,
                    color: muted.withValues(alpha: 0.5),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'No notifications yet',
                    style: TextStyle(color: muted, fontSize: 15),
                  ),
                ],
              ),
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            itemCount: state.items.length,
            separatorBuilder: (_, __) => const SizedBox(height: 10),
            itemBuilder: (context, index) {
              final n = state.items[index];
              return NotificationTile(
                notification: n,
                onTap: () async {
                  if (!n.read) {
                    context.read<NotificationsCubit>().markAsRead(n.id);
                  }

                  // Feedback notifications for chefs open the same feedback
                  // details screen used by the admin dashboard.
                  if (role == NotificationRole.chef &&
                      n.type == NotificationType.newReview) {
                    final orderId = await _resolveOrderDocumentId(n);
                    if (!context.mounted) return;
                    if (orderId == null || orderId.isEmpty) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('The order linked to this feedback could not be found.'),
                        ),
                      );
                      return;
                    }

                    final feedbackSnapshot = await FirebaseEnvironment.store
                        .collection('ratings')
                        .doc(orderId)
                        .get();
                    if (!context.mounted) return;
                    final feedback = feedbackSnapshot.data();
                    if (feedback == null) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('This feedback could not be found.'),
                        ),
                      );
                      return;
                    }

                    Navigator.of(context).push<void>(
                      MaterialPageRoute<void>(
                        builder: (_) => AdminFeedbackDetailsScreen(
                          data: feedback,
                          documentId: feedbackSnapshot.id,
                        ),
                      ),
                    );
                    return;
                  }

                  // Resolve both the Firestore document ID and legacy display IDs.
                  final orderId = await _resolveOrderDocumentId(n);
                  if (!context.mounted) return;
                  if (orderId == null || orderId.isEmpty) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('The order linked to this notification could not be found.'),
                      ),
                    );
                    return;
                  }

                  final store = FirebaseEnvironment.store;
                  final auth = FirebaseEnvironment.auth;
                  final route = switch (role) {
                    NotificationRole.admin => MaterialPageRoute<void>(
                        builder: (_) => BlocProvider<AdminOrdersCubit>(
                          create: (_) => AdminOrdersCubit(
                            () => AdminRepository(auth, store).watchOrders(),
                            confirmDelivery: (id) =>
                                AdminRepository(auth, store).confirmDelivery(id),
                          )..load(),
                          child: AdminOrderDetailsScreen(orderId: orderId),
                        ),
                      ),
                    NotificationRole.chef => MaterialPageRoute<void>(
                        builder: (_) => BlocProvider<ChefOrdersCubit>(
                          create: (_) => ChefOrdersCubit(
                            ChefOrdersRepository(store: store, auth: auth),
                          )..load(),
                          child: ChefOrderDetailsScreen(orderId: orderId),
                        ),
                      ),
                    NotificationRole.customer => MaterialPageRoute<void>(
                        builder: (_) => BlocProvider<OrdersCubit>(
                          create: (_) => OrdersCubit(
                            loadOrders: () => CustomerOrdersRepository(
                              store,
                            ).watchOrders([orderId]),
                          )..load(),
                          child: CustomerOrderDetailsScreen(orderId: orderId),
                        ),
                      ),
                  };
                  Navigator.of(context).push<void>(route);
                },
              );
            },
          );
        },
      ),
    );
  }
}
