import 'package:goodfood_ecosystem/core/theme/light_colors.dart';
import 'package:goodfood_ecosystem/core/widgets/app_snack_bar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/localization/goodfood_localizations.dart';
import '../../../customer_order_management/data/models/order_model.dart';
import '../../../menu/presentation/widgets/meal_image.dart';
import '../../../orders/presentation/widgets/order_status_badge.dart';
import '../../../orders/presentation/widgets/orders_palette.dart';
import '../../../notifications/data/models/app_notification.dart';
import '../../../notifications/presentation/widgets/notification_bell_button.dart';
import '../../data/repositories/chef_orders_source.dart';
import '../view_model/chef_orders_cubit.dart';
import '../view_model/chef_orders_state.dart';

class ChefOrderDetailsScreen extends StatelessWidget {
  const ChefOrderDetailsScreen({
    super.key,
    required this.orderId,
    this.historyOnly = false,
  });

  final String orderId;
  final bool historyOnly;

  OrderModel? _findOrder(ChefOrdersState state) {
    final queues = state.queues;
    if (queues == null) return null;

    // The two Firestore queries can update at different times.
    final lists = historyOnly
        ? [queues.history]
        : [queues.active, queues.ready, queues.incoming, queues.history];
    for (final orders in lists) {
      for (final order in orders) {
        if (order.docId == orderId) return order;
      }
    }
    return null;
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: OrdersPalette.background.inTheme(
      context,
      LightColors.background,
    ),
    appBar: AppBar(
      backgroundColor: OrdersPalette.background.inTheme(
        context,
        LightColors.background,
      ),
      foregroundColor: Colors.white.inTheme(context, LightColors.text),
      title: const AppText('Order Details'),
      actions: const [NotificationBellButton(role: NotificationRole.chef)],
    ),
    body: SafeArea(
      child: BlocConsumer<ChefOrdersCubit, ChefOrdersState>(
        listenWhen: (previous, current) =>
            previous.noticeId != current.noticeId && current.notice != null,
        listener: (context, state) {
          if (ModalRoute.of(context)?.isCurrent == false) return;
          showAppSnackBar(
            context,
            message: state.noticeMessage!,
            kind: switch (state.notice) {
              ChefNotice.accepted || ChefNotice.ready => FeedbackKind.success,
              ChefNotice.conflict => FeedbackKind.warning,
              _ => FeedbackKind.error,
            },
          );
        },
        builder: (context, state) {
          if (state.status == ChefOrdersStatus.loading) {
            return Center(
              child: CircularProgressIndicator(
                color: OrdersPalette.gold.inTheme(
                  context,
                  LightColors.goldText,
                ),
              ),
            );
          }
          if (state.status == ChefOrdersStatus.error) {
            return Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: AppText(
                  'Could not load kitchen orders. Check your connection and Firestore permissions.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: OrdersPalette.muted.inTheme(
                      context,
                      LightColors.secondaryText,
                    ),
                  ),
                ),
              ),
            );
          }
          final order = _findOrder(state);
          if (order == null) {
            return Center(
              child: AppText(
                'This order is no longer available.',
                style: TextStyle(
                  color: OrdersPalette.muted.inTheme(
                    context,
                    LightColors.secondaryText,
                  ),
                ),
              ),
            );
          }

          final cubit = context.read<ChefOrdersCubit>();
          final canAccept =
              order.status == OrderStatus.pending && order.isUnassigned;
          final canMarkReady =
              order.status == OrderStatus.preparing &&
              order.acceptedByChefId == state.queues!.chef.uid;
          final busy = state.busyIds.contains(orderId);
          return Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 680),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 84),
                children: [
                  _summary(context, order, cubit.source.assignmentName(order)),
                  const SizedBox(height: 12),
                  _meals(context, order),
                  if (order.acceptedByChefId == state.queues!.chef.uid &&
                      (order.notes?.trim().isNotEmpty ?? false)) ...[
                    const SizedBox(height: 12),
                    Card(
                      color: OrdersPalette.surface.inTheme(
                        context,
                        LightColors.surface,
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(18),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            AppText(
                              'Chef order notes',
                              style: TextStyle(
                                color: Colors.white.inTheme(
                                  context,
                                  LightColors.text,
                                ),
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              order.notes!,
                              style: TextStyle(
                                color: Colors.white.inTheme(
                                  context,
                                  LightColors.text,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                  if (historyOnly &&
                      order.status == OrderStatus.delivered &&
                      order.acceptedByChefId == state.queues!.chef.uid) ...[
                    const SizedBox(height: 12),
                    _CustomerFeedback(
                      key: ValueKey((state.queues!.chef.uid, order.docId)),
                      source: cubit.source,
                      orderId: order.docId,
                    ),
                  ],
                  if (!historyOnly && (canAccept || canMarkReady)) ...[
                    const SizedBox(height: 20),
                    FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: OrdersPalette.gold.inTheme(
                          context,
                          LightColors.gold,
                        ),
                        foregroundColor: Colors.black.inTheme(
                          context,
                          LightColors.onGold,
                        ),
                        minimumSize: const Size.fromHeight(48),
                      ),
                      onPressed: busy
                          ? null
                          : () {
                              if (canAccept) {
                                cubit.accept(orderId);
                              } else {
                                cubit.markReady(orderId);
                              }
                            },
                      child: busy
                          ? const SizedBox.square(
                              dimension: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : AppText(canAccept ? 'Accept Order' : 'Mark Ready'),
                    ),
                  ],
                ],
              ),
            ),
          );
        },
      ),
    ),
  );

  Widget _summary(BuildContext context, OrderModel order, String? chefName) {
    final localizations = MaterialLocalizations.of(context);
    final created = order.createdAt.toLocal();
    final date = localizations.formatFullDate(created);
    final time = localizations.formatTimeOfDay(TimeOfDay.fromDateTime(created));
    final displayId = order.dispId.isEmpty ? order.docId : order.dispId;
    final customerName = order.clientName?.trim();

    return Card(
      color: OrdersPalette.surface.inTheme(context, LightColors.surface),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 12,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  displayId.startsWith('#') ? displayId : '#$displayId',
                  style: TextStyle(
                    color: Colors.white.inTheme(context, LightColors.text),
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                OrderStatusBadge(status: order.status),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 16,
              runSpacing: 8,
              children: [
                AppText(
                  'Table ${order.tableNo}',
                  style: TextStyle(
                    color: Colors.white.inTheme(context, LightColors.text),
                  ),
                ),
                Text(
                  '${context.tr('Guests')} ${order.noOfGuests}',
                  style: TextStyle(
                    color: Colors.white.inTheme(context, LightColors.text),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              '$date · $time',
              style: TextStyle(
                color: OrdersPalette.muted.inTheme(
                  context,
                  LightColors.secondaryText,
                ),
              ),
            ),
            if (customerName != null && customerName.isNotEmpty)
              _person(context, 'Customer', customerName),
            if (chefName != null && chefName.trim().isNotEmpty)
              _person(context, 'Assigned chef', chefName),
          ],
        ),
      ),
    );
  }

  Widget _person(BuildContext context, String label, String name) => Padding(
    padding: const EdgeInsets.only(top: 8),
    child: Wrap(
      spacing: 8,
      children: [
        AppText(
          label,
          style: TextStyle(
            color: OrdersPalette.gold.inTheme(context, LightColors.goldText),
          ),
        ),
        Text(
          name,
          style: TextStyle(
            color: Colors.white.inTheme(context, LightColors.text),
          ),
        ),
      ],
    ),
  );

  Widget _meals(BuildContext context, OrderModel order) => Card(
    color: OrdersPalette.surface.inTheme(context, LightColors.surface),
    child: Column(
      children: [
        for (final meal in order.meals)
          ListTile(
            leading: meal.mealImage.trim().isEmpty
                ? null
                : ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: MealImage(
                      url: meal.mealImage,
                      width: 48,
                      height: 48,
                    ),
                  ),
            title: Text(meal.mealName, style: TextStyle(color: Colors.white.inTheme(context, LightColors.text))),
            subtitle: (meal.optionsLabel.isEmpty && meal.specialNotes == null)
                ? null
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (meal.optionsLabel.isNotEmpty) Text(meal.optionsLabel, style: const TextStyle(fontSize: 12)),
                      if (meal.specialNotes != null) Text('Note: ${meal.specialNotes}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                    ],
                  ),
            trailing: Text(
              '×${meal.quantity}',
              style: TextStyle(
                color: OrdersPalette.gold.inTheme(
                  context,
                  LightColors.goldText,
                ),
              ),
            ),
          ),
      ],
    ),
  );
}

class _CustomerFeedback extends StatefulWidget {
  const _CustomerFeedback({
    super.key,
    required this.source,
    required this.orderId,
  });

  final ChefOrdersSource source;
  final String orderId;

  @override
  State<_CustomerFeedback> createState() => _CustomerFeedbackState();
}

class _CustomerFeedbackState extends State<_CustomerFeedback> {
  late final _feedback = widget.source.watchOrderFeedback(widget.orderId);

  @override
  Widget build(BuildContext context) {
    final textColor = Colors.white.inTheme(context, LightColors.text);
    final muted = OrdersPalette.muted.inTheme(
      context,
      LightColors.secondaryText,
    );
    final gold = OrdersPalette.gold.inTheme(context, LightColors.goldText);
    return Card(
      color: OrdersPalette.surface.inTheme(context, LightColors.surface),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AppText(
              'Customer Feedback',
              style: TextStyle(color: textColor, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            StreamBuilder(
              stream: _feedback,
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return AppText(
                    'Could not load customer feedback.',
                    style: TextStyle(color: muted),
                  );
                }
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return SizedBox.square(
                    dimension: 18,
                    child: CircularProgressIndicator(
                      color: gold,
                      strokeWidth: 2,
                    ),
                  );
                }
                final feedback = snapshot.data;
                if (feedback == null) {
                  return AppText(
                    'Not rated yet',
                    style: TextStyle(color: muted),
                  );
                }
                final rating = feedback['overallRating'] as num;
                final notes = feedback['notes'] as String?;
                final mealRatings = (feedback['mealRatings'] as List?) ?? const [];
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: List.generate(5, (index) {
                            final remaining = rating - index;
                            return Icon(
                              remaining >= 1
                                  ? Icons.star
                                  : remaining > 0
                                  ? Icons.star_half
                                  : Icons.star_border,
                              color: gold,
                              size: 18,
                            );
                          }),
                        ),
                        Text(
                          '${rating.toStringAsFixed(1)}/5',
                          style: TextStyle(color: textColor),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text('Meal ratings', style: TextStyle(color: textColor, fontWeight: FontWeight.w600)),
                    if (mealRatings.isEmpty) Text('No individual meal ratings.', style: TextStyle(color: muted)),
                    for (final item in mealRatings) if (item is Map) Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text('${item['mealName'] ?? item['name'] ?? item['mealId'] ?? 'Meal'} · ${item['rating'] ?? '—'}/5', style: TextStyle(color: muted)),
                    ),
                    const SizedBox(height: 10),
                    Text('Comment', style: TextStyle(color: textColor, fontWeight: FontWeight.w600)),
                    Text(notes?.trim().isNotEmpty == true ? notes! : 'No written comment', style: TextStyle(color: notes?.trim().isNotEmpty == true ? textColor : muted)),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
