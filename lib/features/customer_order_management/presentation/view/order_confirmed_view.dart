import 'package:goodfood_ecosystem/core/theme/light_colors.dart';
import 'package:goodfood_ecosystem/core/widgets/app_snack_bar.dart';
import 'package:goodfood_ecosystem/core/firebase/firebase_environment.dart';
import 'package:goodfood_ecosystem/core/localization/goodfood_localizations.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:goodfood_ecosystem/features/chef_bot/chef_bot_overlay.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:goodfood_ecosystem/core/constants/app_colors.dart';
import 'package:goodfood_ecosystem/core/constants/app_fonts.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:goodfood_ecosystem/features/customer_order_management/data/models/order_item_model.dart';
import 'package:goodfood_ecosystem/features/customer_order_management/data/models/payment_model.dart';
import 'package:goodfood_ecosystem/features/customer_order_management/data/models/order_model.dart';
import 'package:goodfood_ecosystem/features/customer_order_management/data/repositry/cart_repo.dart';
import 'package:goodfood_ecosystem/features/customer_order_management/presentation/view_model/customer_order_cubit.dart';
import 'package:goodfood_ecosystem/features/menu/data/repositories/menu_repository.dart';
import 'package:goodfood_ecosystem/features/menu/data/services/menu_cache_factory.dart';
import 'package:goodfood_ecosystem/features/menu/data/services/menu_remote_service.dart';
import 'package:goodfood_ecosystem/features/menu/presentation/view/menu_screen.dart';
import 'package:hive/hive.dart';
import '../../../orders/presentation/navigation/customer_orders_navigation.dart';
import '../view_model/customer_order_state.dart';

class OrderConfirmedView extends StatelessWidget {
  const OrderConfirmedView({super.key, this.repository, this.cartRepo});

  final MenuRepository? repository;
  final CartRepo? cartRepo;

  void _backToMenu(BuildContext context) {
    final orderCubit = context.read<CustomerOrderCubit>();

    final cRepo =
        cartRepo ?? CartRepo(cartBox: Hive.box<OrderItemModel>('cartBox'));
    cRepo.clearCart();

    final menuRepo =
        repository ??
        MenuRepository(
          MenuRemoteService(FirebaseEnvironment.store),
          mealLocalCache: createMenuLocalCache(),
        );

    final newOrderCubit = CustomerOrderCubit()
      ..tableNo = orderCubit.tableNo
      ..noOfGuests = orderCubit.noOfGuests
      ..name = orderCubit.name;

    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(
        settings: const ChefBotCustomerRoute(),
        builder: (_) => BlocProvider(
          create: (_) => newOrderCubit,
          child: MenuScreen(
            repository: menuRepo,
            repo: cRepo,
            customerOrderCubit: newOrderCubit,
          ),
        ),
      ),
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final orderCubit = context.watch<CustomerOrderCubit>();
    final initialOrder = orderCubit.order;
    final orderId = initialOrder?.docId ?? orderCubit.pendingOrderId;

    final orderStream = orderId == null || orderId.isEmpty
        ? null
        : FirebaseEnvironment.store
              .collection('orders')
              .doc(orderId)
              .snapshots();

    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: orderStream,
      builder: (context, snapshot) {
        final streamedOrder = snapshot.hasData && snapshot.data!.exists
            ? OrderModel.tryFromDocument(snapshot.data!)
            : null;
        final order = streamedOrder ?? initialOrder;

        final dispId = order?.dispId.isNotEmpty == true
            ? order!.dispId
            : (orderCubit.pendingOrderId != null
                  ? 'GF-${orderCubit.pendingOrderId!.substring(0, 6).toUpperCase()}'
                  : '#1024');

        final tableNo = order?.tableNo ?? orderCubit.tableNo ?? 5;
        final meals = order?.meals ?? <OrderItemModel>[];
        final total = order?.total ?? 0.0;
        final status = order?.status.name ?? 'pending';
        final isPaid = snapshot.data?.data()?['payment_status'] == 'paid';

        return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        _backToMenu(context);
      },
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;
          final isWide = width >= 800;
          final isSmall = width < 360;
          final horizontalPadding = isSmall ? 10.0 : (isWide ? 24.0 : 16.0);

          return Scaffold(
            backgroundColor: const Color(
              0xFF0B1019,
            ).inTheme(context, LightColors.background),
            appBar: AppBar(
              backgroundColor: const Color(
                0xFF0B1019,
              ).inTheme(context, LightColors.background),
              elevation: 0,
              automaticallyImplyLeading: false,
              centerTitle: true,
              title: FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.restaurant_menu,
                      color: AppColors.goldLight.inTheme(
                        context,
                        LightColors.goldText,
                      ),
                      size: isWide ? 34 : 20,
                    ),
                    const SizedBox(width: 8),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        AppText(
                          "GOODFOOD",
                          style: TextStyle(
                            color: Colors.white.inTheme(
                              context,
                              LightColors.text,
                            ),
                            fontWeight: FontWeight.bold,
                            fontSize: isWide ? 30 : 16,
                            letterSpacing: 1.2,
                          ),
                        ),
                        AppText(
                          "RESTAURANT",
                          style: AppFonts.smallGoldTiltle
                              .inTheme(context, LightColors.goldText)
                              .copyWith(
                                fontSize: isWide ? 13 : 8,
                                letterSpacing: 1.5,
                                fontWeight: FontWeight.bold,
                              ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              actions: [
                
                Padding(
                  padding: EdgeInsetsDirectional.only(
                    end: isSmall ? 8.0 : 16.0,
                  ),
                  child: InkWell(
                    onTap: () => _backToMenu(context),
                    borderRadius: BorderRadius.circular(20),
                    child: Container(
                      width: isSmall ? 32 : 36,
                      height: isSmall ? 32 : 36,
                      decoration: BoxDecoration(
                        color: const Color(
                          0xFF1E2838,
                        ).inTheme(context, LightColors.secondarySurface),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        Icons.close,
                        color: const Color(
                          0xFF94A3B8,
                        ).inTheme(context, LightColors.secondaryText),
                        size: isSmall ? 16 : 18,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            body: Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: isWide ? 1050 : 580),
                child: SingleChildScrollView(
                  padding: EdgeInsets.symmetric(
                    horizontal: horizontalPadding,
                    vertical: 8.0,
                  ),
                  child: isWide
                      ? Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Left column: Success Hero + Status Card
                            Expanded(
                              flex: 5,
                              child: Column(
                                children: [
                                  _buildHero(context, isSmall),
                                  const SizedBox(height: 24),
                                  _buildStatusCard(
                                    context,
                                    dispId,
                                    tableNo,
                                    meals,
                                    status,
                                    isSmall,
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 24),
                            // Right column: Overview Card + Action Buttons
                            Expanded(
                              flex: 6,
                              child: Column(
                                children: [
                                  _buildOverviewCard(
                                    context,
                                    meals,
                                    total,
                                    isSmall,
                                    isPaid,
                                  ),
                                  const SizedBox(height: 24),
                                  _buildActionButtons(context, isSmall, isPaid),
                                ],
                              ),
                            ),
                          ],
                        )
                      : Column(
                          children: [
                            _buildHero(context, isSmall),
                            const SizedBox(height: 20),
                            _buildStatusCard(
                              context,
                              dispId,
                              tableNo,
                              meals,
                              status,
                              isSmall,
                            ),
                            const SizedBox(height: 16),
                            _buildOverviewCard(context, meals, total, isSmall, isPaid),
                            const SizedBox(height: 24),
                            _buildActionButtons(context, isSmall, isPaid),
                            const SizedBox(height: 20),
                          ],
                        ),
                ),
              ),
            ),
          );
        },
      ),
      );
      },
    );
  }

  Widget _buildHero(BuildContext context, bool isSmall) {
    return Column(
      children: [
        const SizedBox(height: 8),
        Center(
          child: Container(
            width: isSmall ? 68 : 78,
            height: isSmall ? 68 : 78,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: const Color(
                0xFF181510,
              ).inTheme(context, LightColors.background),
              border: Border.all(
                color: AppColors.goldLight.inTheme(context, LightColors.gold),
                width: 2.5,
              ),
              boxShadow: [
                BoxShadow(
                  color: AppColors.goldLight
                      .inTheme(context, LightColors.gold)
                      .withValues(alpha: 0.25),
                  blurRadius: 24,
                  spreadRadius: 2,
                ),
              ],
            ),
            child: Icon(
              Icons.check,
              color: AppColors.goldLight.inTheme(context, LightColors.goldText),
              size: isSmall ? 34 : 40,
            ),
          ),
        ),
        const SizedBox(height: 16),
        AppText(
          "Order Confirmed!",
          style: TextStyle(
            color: Colors.white.inTheme(context, LightColors.text),
            fontSize: isSmall ? 20 : 24,
            fontWeight: FontWeight.bold,
          ),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 8),
        AppText(
          "Your order has been placed and is currently\nbeing prepared in the kitchen.",
          textAlign: TextAlign.center,
          style: TextStyle(
            color: const Color(
              0xFF94A3B8,
            ).inTheme(context, LightColors.secondaryText),
            fontSize: isSmall ? 12 : 13,
            height: 1.4,
          ),
        ),
      ],
    );
  }

  String _statusLabel(String status) {
    switch (status.toLowerCase()) {
      case 'pending':
        return 'Pending';
      case 'preparing':
        return 'Preparing';
      case 'ready':
        return 'Ready to Serve';
      case 'delivered':
        return 'Delivered';
      case 'canceled':
      case 'cancelled':
        return 'Canceled';
      default:
        return 'In Progress';
    }
  }

  Widget _buildStatusCard(
    BuildContext context,
    String dispId,
    int tableNo,
    List<OrderItemModel> meals,
    String status,
    bool isSmall,
  ) {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF141C28).inTheme(context, LightColors.surface),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: const Color(0xFF1F293B).inTheme(context, LightColors.border),
        ),
      ),
      padding: EdgeInsets.all(isSmall ? 12 : 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    AppText(
                      "Order $dispId",
                      style: TextStyle(
                        color: Colors.white.inTheme(context, LightColors.text),
                        fontSize: isSmall ? 14 : 16,
                        fontWeight: FontWeight.bold,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(
                          0xFF382A15,
                        ).inTheme(context, LightColors.secondarySurface),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: AppText(
                        _statusLabel(status),
                        style: TextStyle(
                          color: AppColors.goldLight.inTheme(
                            context,
                            LightColors.goldText,
                          ),
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  AppText(
                    "EST. WAITING TIME",
                    style: TextStyle(
                      color: const Color(
                        0xFF64748B,
                      ).inTheme(context, LightColors.secondaryText),
                      fontSize: isSmall ? 8 : 9,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 0.5,
                    ),
                  ),
                  const SizedBox(height: 2),
                  AppText(
                    "15-20 min",
                    style: TextStyle(
                      color: AppColors.goldLight.inTheme(
                        context,
                        LightColors.goldText,
                      ),
                      fontSize: isSmall ? 12 : 13,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 4),
          AppText(
            "Table $tableNo • ${meals.length} items",
            style: TextStyle(
              color: const Color(
                0xFF64748B,
              ).inTheme(context, LightColors.secondaryText),
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 16),
          // Progress line tracker
          Row(
            children: [
              Expanded(
                child: Container(
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.goldLight.inTheme(
                      context,
                      LightColors.gold,
                    ),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Container(
                  height: 4,
                  decoration: BoxDecoration(
                    color: const Color(
                      0xFF243042,
                    ).inTheme(context, LightColors.border),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Container(
                  height: 4,
                  decoration: BoxDecoration(
                    color: const Color(
                      0xFF243042,
                    ).inTheme(context, LightColors.border),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          // Labels safely expanded to never overflow
          Row(
            children: [
              Expanded(
                child: Row(
                  children: [
                    Container(
                      width: 5,
                      height: 5,
                      decoration: BoxDecoration(
                        color: AppColors.goldLight.inTheme(
                          context,
                          LightColors.gold,
                        ),
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 4),
                    Flexible(
                      child: AppText(
                        "Sent to Kitchen",
                        style: TextStyle(
                          color: AppColors.goldLight.inTheme(
                            context,
                            LightColors.goldText,
                          ),
                          fontSize: isSmall ? 10 : 11,
                          fontWeight: FontWeight.w600,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: AppText(
                  "Preparing",
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: const Color(
                      0xFF64748B,
                    ).inTheme(context, LightColors.secondaryText),
                    fontSize: isSmall ? 10 : 11,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Expanded(
                child: AppText(
                  "Ready to Serve",
                  textAlign: TextAlign.end,
                  style: TextStyle(
                    color: const Color(
                      0xFF64748B,
                    ).inTheme(context, LightColors.secondaryText),
                    fontSize: isSmall ? 10 : 11,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildOverviewCard(
    BuildContext context,
    List<OrderItemModel> meals,
    double total,
    bool isSmall,
    bool isPaid,
  ) {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF141C28).inTheme(context, LightColors.surface),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: const Color(0xFF1F293B).inTheme(context, LightColors.border),
        ),
      ),
      padding: EdgeInsets.all(isSmall ? 12 : 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            spacing: 12,
            runSpacing: 4,
            children: [
              AppText(
                "ORDER OVERVIEW",
                style: TextStyle(
                  color: const Color(
                    0xFF94A3B8,
                  ).inTheme(context, LightColors.secondaryText),
                  fontSize: isSmall ? 11 : 12,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 0.8,
                ),
              ),
              AppText(
                "\$${total.toStringAsFixed(2)} ${isPaid ? "Paid" : "Unpaid"}",
                style: TextStyle(
                  color: AppColors.goldLight.inTheme(
                    context,
                    LightColors.goldText,
                  ),
                  fontSize: isSmall ? 12 : 13,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (meals.isEmpty)
            Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Center(
                child: AppText(
                  "No meals listed",
                  style: TextStyle(
                    color: const Color(
                      0xFF64748B,
                    ).inTheme(context, LightColors.secondaryText),
                  ),
                ),
              ),
            )
          else
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: meals.length,
              separatorBuilder: (context, index) => const SizedBox(height: 14),
              itemBuilder: (context, index) {
                final meal = meals[index];
                return Row(
                  children: [
                    Container(
                      width: isSmall ? 32 : 38,
                      height: isSmall ? 32 : 38,
                      decoration: BoxDecoration(
                        color: const Color(
                          0xFF1E2838,
                        ).inTheme(context, LightColors.secondarySurface),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: meal.mealImage.isNotEmpty
                            ? CachedNetworkImage(
                                imageUrl: meal.mealImage,
                                fit: BoxFit.cover,
                                errorWidget: (context, url, error) => Icon(
                                  Icons.restaurant,
                                  color: AppColors.goldLight.inTheme(
                                    context,
                                    LightColors.goldText,
                                  ),
                                  size: 18,
                                ),
                              )
                            : Icon(
                                Icons.restaurant,
                                color: AppColors.goldLight.inTheme(
                                  context,
                                  LightColors.goldText,
                                ),
                                size: 18,
                              ),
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
                              color: Colors.white.inTheme(
                                context,
                                LightColors.text,
                              ),
                              fontSize: isSmall ? 13 : 14,
                              fontWeight: FontWeight.w600,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          if (meal.optionsLabel.isNotEmpty) ...[
                            const SizedBox(height: 2),
                            Text(meal.optionsLabel, maxLines: 1, overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 11, color: Colors.grey)),
                          ],
                          if (meal.specialNotes != null)
                            Text('Note: ${meal.specialNotes}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11, color: Colors.orangeAccent)),
                          const SizedBox(height: 2),
                          AppText(
                            "Qty: ${meal.quantity}",
                            style: TextStyle(
                              color: const Color(
                                0xFF64748B,
                              ).inTheme(context, LightColors.secondaryText),
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                    AppText(
                      "\$${(meal.unitPrice * meal.quantity).toStringAsFixed(2)}",
                      style: TextStyle(
                        color: Colors.white.inTheme(context, LightColors.text),
                        fontSize: isSmall ? 13 : 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                );
              },
            ),
        ],
      ),
    );
  }

  Widget _buildActionButtons(BuildContext context, bool isSmall, bool isPaid) {
    final cubit = context.read<CustomerOrderCubit>();
    final confirmedId =
        cubit.state is UpdatePaymentSuccessState ||
            cubit.state is PlaceOrderSuccessState
        ? cubit.order?.docId
        : null;
    return Column(
      children: [
        if (!isPaid)
          BlocBuilder<CustomerOrderCubit, CustomerOrderState>(
            builder: (context, state) {
              final paying = state is UpdatePaymentLoadingState;
              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: ElevatedButton.icon(
                  onPressed: paying
                      ? null
                      : () => cubit.updatePayment(PaymentMethod.cash),
                  icon: paying
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.payment_rounded),
                  label: Text(paying ? 'Processing...' : 'Pay Now'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.goldDark.inTheme(
                      context,
                      LightColors.gold,
                    ),
                    foregroundColor: Colors.black,
                    minimumSize: const Size(double.infinity, 52),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),
              );
            },
          ),
        if (cubit.trackingWarning != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: AppInlineFeedback(
              cubit.trackingWarning!,
              kind: FeedbackKind.warning,
            ),
          ),
        ElevatedButton(
          onPressed: () =>
              openCustomerOrders(context, confirmedOrderId: confirmedId),
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.goldDark.inTheme(
              context,
              LightColors.gold,
            ),
            minimumSize: const Size(double.infinity, 52),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
            elevation: 4,
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                AppText(
                  "Track Your Order",
                  style: TextStyle(
                    color: Colors.black.inTheme(context, LightColors.onGold),
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                SizedBox(width: 4),
                Icon(
                  Icons.chevron_right,
                  color: Colors.black.inTheme(context, LightColors.onGold),
                  size: 20,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        OutlinedButton(
          onPressed: () => _backToMenu(context),
          style: OutlinedButton.styleFrom(
            backgroundColor: const Color(
              0xFF141C28,
            ).inTheme(context, LightColors.surface),
            minimumSize: const Size(double.infinity, 52),
            side: BorderSide(
              color: const Color(
                0xFF243042,
              ).inTheme(context, LightColors.border),
            ),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
          child: AppText(
            "Back to Menu",
            style: TextStyle(
              color: Colors.white.inTheme(context, LightColors.text),
              fontSize: 15,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }
}
