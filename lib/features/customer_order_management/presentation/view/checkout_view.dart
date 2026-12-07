import 'package:goodfood_ecosystem/core/theme/light_colors.dart';
import 'package:goodfood_ecosystem/core/widgets/app_snack_bar.dart';
import 'package:goodfood_ecosystem/core/localization/goodfood_localizations.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:goodfood_ecosystem/features/chef_bot/chef_bot_overlay.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:goodfood_ecosystem/core/constants/app_assets.dart';
import 'package:goodfood_ecosystem/core/constants/app_colors.dart';
import 'package:goodfood_ecosystem/core/constants/app_fonts.dart';
import 'package:goodfood_ecosystem/features/customer_order_management/data/models/order_item_model.dart';
import 'package:goodfood_ecosystem/features/customer_order_management/data/models/payment_model.dart';
import 'package:goodfood_ecosystem/features/customer_order_management/data/repositry/cart_repo.dart';
import 'package:goodfood_ecosystem/features/customer_order_management/presentation/view/order_confirmed_view.dart';
import 'package:goodfood_ecosystem/features/customer_order_management/presentation/view_model/cart_cubit.dart';
import 'package:goodfood_ecosystem/features/customer_order_management/presentation/view_model/customer_order_cubit.dart';
import 'package:goodfood_ecosystem/features/customer_order_management/presentation/view_model/customer_order_state.dart';
import 'package:goodfood_ecosystem/features/menu/data/repositories/menu_repository.dart';

class CheckoutView extends StatefulWidget {
  const CheckoutView({super.key, this.repository, this.cartRepo});

  final MenuRepository? repository;
  final CartRepo? cartRepo;

  @override
  State<CheckoutView> createState() => _CheckoutViewState();
}

class _CheckoutViewState extends State<CheckoutView> {
  PaymentMethod _selectedPaymentMethod = PaymentMethod.cash;
  bool _isNameEnabled = true;
  late int _guestsCount;
  bool _isInitialized = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_isInitialized) {
      final orderCubit = context.read<CustomerOrderCubit>();
      _guestsCount = orderCubit.noOfGuests ?? orderCubit.order?.noOfGuests ?? 1;
      _isInitialized = true;
    }
  }

  void _onContinueToPayment(BuildContext context) async {
    final orderCubit = context.read<CustomerOrderCubit>();
    final cartCubit = context.read<CartCubit>();

    if (orderCubit.order == null && cartCubit.cartItems.isNotEmpty) {
      await orderCubit.placeOrder(
        cartCubit.cartItems,
        cartCubit.subTotal,
        cartCubit.total,
        cartCubit.tax,
      );
      if (orderCubit.state is! PlaceOrderSuccessState) return;
    }

    await orderCubit.updatePayment(_selectedPaymentMethod);
  }

  @override
  Widget build(BuildContext context) {
    final orderCubit = context.watch<CustomerOrderCubit>();
    final cartCubit = context.watch<CartCubit>();

    final tableNo = orderCubit.tableNo ?? orderCubit.order?.tableNo ?? 5;
    final clientName = orderCubit.name ?? orderCubit.order?.clientName;

    final List<OrderItemModel> items =
        (orderCubit.order?.meals != null && orderCubit.order!.meals.isNotEmpty)
        ? orderCubit.order!.meals
        : cartCubit.cartItems;

    final double subtotal = orderCubit.order?.subtotal ?? cartCubit.subTotal;
    final double serviceCharge =
        orderCubit.order?.serviceCharge ?? cartCubit.tax;
    final double total = orderCubit.order?.total ?? cartCubit.total;

    return BlocListener<CustomerOrderCubit, CustomerOrderState>(
      listener: (context, state) async {
        if (state is UpdatePaymentSuccessState) {
          // Clear both persistent Hive data and the Cart Cubit's in-memory
          // list only after the order/payment write has succeeded.
          await cartCubit.clearCart();
          if (!context.mounted) return;
          Navigator.push(
            context,
            MaterialPageRoute(
              settings: const ChefBotCustomerRoute(),
              builder: (_) => BlocProvider.value(
                value: context.read<CustomerOrderCubit>(),
                child: OrderConfirmedView(
                  repository: widget.repository,
                  cartRepo: widget.cartRepo,
                ),
              ),
            ),
          );
        }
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
              leading: Padding(
                padding: const EdgeInsets.all(8.0),
                child: InkWell(
                  onTap: () => Navigator.pop(context),
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    decoration: BoxDecoration(
                      color: const Color(
                        0xFF141C28,
                      ).inTheme(context, LightColors.surface),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: const Color(
                          0xFF222D3D,
                        ).inTheme(context, LightColors.border),
                      ),
                    ),
                    child: Icon(
                      Icons.arrow_back_ios_new,
                      size: 16,
                      color: Colors.white.inTheme(context, LightColors.text),
                    ),
                  ),
                ),
              ),
              centerTitle: true,
              title: FittedBox(
                fit: BoxFit.scaleDown,
                child: Column(
                  children: [
                    AppText(
                      "Checkout",
                      style: AppFonts.boldSubTitleWhite18
                          .inTheme(context, LightColors.text)
                          .copyWith(
                            fontSize: isWide ? 30 : (isSmall ? 16 : 18),
                          ),
                    ),
                    const SizedBox(height: 2),
                    AppText(
                      "GOODFOOD DINING",
                      style: AppFonts.smallGoldTiltle
                          .inTheme(context, LightColors.goldText)
                          .copyWith(
                            fontSize: isWide ? 14 : (isSmall ? 8 : 10),
                            letterSpacing: 1.2,
                            fontWeight: FontWeight.bold,
                          ),
                    ),
                  ],
                ),
              ),
              actions: [
                
                Padding(
                  padding: EdgeInsetsDirectional.only(
                    end: isSmall ? 8.0 : 16.0,
                  ),
                  child: Center(
                    child: Container(
                      padding: EdgeInsets.symmetric(
                        horizontal: isSmall ? 8 : 10,
                        vertical: isSmall ? 4 : 5,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(
                          0xFF1E1C16,
                        ).inTheme(context, LightColors.secondarySurface),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: AppColors.goldLight
                              .inTheme(context, LightColors.gold)
                              .withValues(alpha: 0.4),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 6,
                            height: 6,
                            decoration: BoxDecoration(
                              color: AppColors.goldLight.inTheme(
                                context,
                                LightColors.gold,
                              ),
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 6),
                          AppText(
                            "Table $tableNo",
                            style: TextStyle(
                              color: AppColors.goldLight.inTheme(
                                context,
                                LightColors.goldText,
                              ),
                              fontSize: isSmall ? 11 : 12,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
            body: Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: isWide ? 1050 : 580),
                child: SizedBox(
                  width: double.infinity,
                  child: SingleChildScrollView(
                    padding: EdgeInsets.symmetric(
                      horizontal: horizontalPadding,
                      vertical: 12.0,
                    ),
                    child: isWide
                        ? Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // Left Column: Customer Details + Order Summary
                              Expanded(
                                flex: 6,
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    _buildCustomerDetailsCard(
                                      clientName,
                                      isSmall,
                                    ),
                                    const SizedBox(height: 16),
                                    _buildOrderSummaryCard(
                                      items,
                                      subtotal,
                                      serviceCharge,
                                      total,
                                      isSmall,
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 24),
                              // Right Column: Payment Method + Payment Button
                              Expanded(
                                flex: 5,
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    AppText(
                                      "Payment Method",
                                      style: AppFonts.boldSubTitleWhite18
                                          .inTheme(context, LightColors.text)
                                          .copyWith(fontSize: 16),
                                    ),
                                    const SizedBox(height: 12),
                                    _buildPaymentOption(
                                      method: PaymentMethod.cash,
                                      icon: Icons.payments_outlined,
                                      title: "Cash at Counter",
                                      subtitle:
                                          "Pay physically with cash or invoice",
                                      isSmall: isSmall,
                                    ),
                                    const SizedBox(height: 10),
                                    _buildPaymentOption(
                                      method: PaymentMethod.card,
                                      icon: Icons.credit_card_outlined,
                                      title: "Card Payment",
                                      subtitle:
                                          "Credit or debit terminal at table",
                                      isSmall: isSmall,
                                    ),
                                    const SizedBox(height: 10),
                                    _buildPaymentOption(
                                      method: PaymentMethod.mobileWallet,
                                      icon: Icons.phone_iphone_outlined,
                                      title: "Mobile Wallet",
                                      subtitle: "Instant contactless checkout",
                                      badgeText: "APPLE PAY",
                                      isSmall: isSmall,
                                    ),
                                    const SizedBox(height: 24),
                                    _buildPayButton(context),
                                  ],
                                ),
                              ),
                            ],
                          )
                        : Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _buildCustomerDetailsCard(clientName, isSmall),
                              const SizedBox(height: 16),
                              _buildOrderSummaryCard(
                                items,
                                subtotal,
                                serviceCharge,
                                total,
                                isSmall,
                              ),
                              const SizedBox(height: 20),
                              AppText(
                                "Payment Method",
                                style: AppFonts.boldSubTitleWhite18
                                    .inTheme(context, LightColors.text)
                                    .copyWith(fontSize: 16),
                              ),
                              const SizedBox(height: 12),
                              _buildPaymentOption(
                                method: PaymentMethod.cash,
                                icon: Icons.payments_outlined,
                                title: "Cash at Counter",
                                subtitle: "Pay physically with cash or invoice",
                                isSmall: isSmall,
                              ),
                              const SizedBox(height: 10),
                              _buildPaymentOption(
                                method: PaymentMethod.card,
                                icon: Icons.credit_card_outlined,
                                title: "Card Payment",
                                subtitle: "Credit or debit terminal at table",
                                isSmall: isSmall,
                              ),
                              const SizedBox(height: 10),
                              _buildPaymentOption(
                                method: PaymentMethod.mobileWallet,
                                icon: Icons.phone_iphone_outlined,
                                title: "Mobile Wallet",
                                subtitle: "Instant contactless checkout",
                                badgeText: "APPLE PAY",
                                isSmall: isSmall,
                              ),
                              //const SizedBox(height: 24),
                              const SizedBox(height: 24),
                              _buildPayButton(context),
                              const SizedBox(height: 16),
                            ],
                          ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildPayButton(BuildContext context) {
    return BlocBuilder<CustomerOrderCubit, CustomerOrderState>(
      builder: (context, state) {
        final isLoading =
            state is UpdatePaymentLoadingState ||
            state is PlaceOrderLoadingState;
        final error = switch (state) {
          PlaceOrderFailState() => state.msg,
          UpdatePaymentFailState() => state.msg,
          _ => null,
        };
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (error != null) ...[
              AppInlineFeedback(error),
              const SizedBox(height: 10),
            ],
            ElevatedButton(
              onPressed: isLoading ? null : () => _onContinueToPayment(context),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.goldDark.inTheme(
                  context,
                  LightColors.gold,
                ),
                disabledBackgroundColor: AppColors.goldDark
                    .inTheme(context, LightColors.gold)
                    .withValues(alpha: 0.6),
                minimumSize: const Size(double.infinity, 54),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                elevation: 6,
                shadowColor: AppColors.goldDark
                    .inTheme(context, LightColors.gold)
                    .withValues(alpha: 0.35),
              ),
              child: isLoading
                  ? SizedBox(
                      width: 24,
                      height: 24,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.5,
                        color: Colors.black.inTheme(
                          context,
                          LightColors.onGold,
                        ),
                      ),
                    )
                  : Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        AppText(
                          "Continue to Payment",
                          style: TextStyle(
                            color: Colors.black.inTheme(
                              context,
                              LightColors.onGold,
                            ),
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        SizedBox(width: 8),
                        Icon(
                          Icons.arrow_forward,
                          color: Colors.black.inTheme(
                            context,
                            LightColors.onGold,
                          ),
                          size: 20,
                        ),
                      ],
                    ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildCustomerDetailsCard(String? clientName, bool isSmall) {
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
        children: [
          Row(
            children: [
              Container(
                width: isSmall ? 32 : 36,
                height: isSmall ? 32 : 36,
                decoration: BoxDecoration(
                  color: const Color(
                    0xFF1E2536,
                  ).inTheme(context, LightColors.secondarySurface),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  Icons.person_outline,
                  color: AppColors.goldLight.inTheme(
                    context,
                    LightColors.goldText,
                  ),
                  size: isSmall ? 18 : 20,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: AppText(
                  "Customer Details",
                  style: AppFonts.boldSubTitleWhite18
                      .inTheme(context, LightColors.text)
                      .copyWith(fontSize: isSmall ? 14 : 16),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: const Color(
                    0xFF1E293B,
                  ).inTheme(context, LightColors.secondarySurface),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: AppText(
                  "Dine-In",
                  style: TextStyle(
                    color: const Color(
                      0xFF94A3B8,
                    ).inTheme(context, LightColors.secondaryText),
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          // Number of Guests
          Row(
            children: [
              Icon(
                Icons.people_outline,
                color: const Color(
                  0xFF94A3B8,
                ).inTheme(context, LightColors.secondaryText),
                size: 20,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AppText(
                      "Number of Guests",
                      style: AppFonts.boldSubTitleWhite18
                          .inTheme(context, LightColors.text)
                          .copyWith(fontSize: isSmall ? 13 : 14),
                    ),
                    const SizedBox(height: 2),
                    AppText(
                      "Standard table arrangement",
                      style: TextStyle(
                        color: const Color(
                          0xFF64748B,
                        ).inTheme(context, LightColors.secondaryText),
                        fontSize: isSmall ? 11 : 12,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: const Color(
                    0xFF0F1722,
                  ).inTheme(context, LightColors.secondarySurface),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: const Color(
                      0xFF243042,
                    ).inTheme(context, LightColors.border),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    InkWell(
                      onTap: () {
                        if (_guestsCount > 1) {
                          setState(() => _guestsCount--);
                          context.read<CustomerOrderCubit>().updateGuests(
                            _guestsCount,
                          );
                        }
                      },
                      borderRadius: BorderRadius.circular(8),
                      child: Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 4,
                        ),
                        child: AppText(
                          "-",
                          style: TextStyle(
                            color: const Color(
                              0xFF94A3B8,
                            ).inTheme(context, LightColors.secondaryText),
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      child: AppText(
                        "$_guestsCount",
                        style: TextStyle(
                          color: Colors.white.inTheme(
                            context,
                            LightColors.text,
                          ),
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    InkWell(
                      onTap: () {
                        setState(() => _guestsCount++);
                        context.read<CustomerOrderCubit>().updateGuests(
                          _guestsCount,
                        );
                      },
                      borderRadius: BorderRadius.circular(8),
                      child: Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 4,
                        ),
                        child: AppText(
                          "+",
                          style: TextStyle(
                            color: const Color(
                              0xFF94A3B8,
                            ).inTheme(context, LightColors.secondaryText),
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          Divider(
            color: const Color(
              0xFF1E293B,
            ).inTheme(context, LightColors.secondarySurface),
            height: 28,
          ),
          // Your Name
          Row(
            children: [
              Icon(
                Icons.notifications_none,
                color: const Color(
                  0xFF94A3B8,
                ).inTheme(context, LightColors.secondaryText),
                size: 20,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AppText(
                      clientName != null && clientName.isNotEmpty
                          ? clientName
                          : "Your Name",
                      style: AppFonts.boldSubTitleWhite18
                          .inTheme(context, LightColors.text)
                          .copyWith(fontSize: isSmall ? 13 : 14),
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    AppText(
                      "Display on waiter terminal",
                      style: TextStyle(
                        color: const Color(
                          0xFF64748B,
                        ).inTheme(context, LightColors.secondaryText),
                        fontSize: isSmall ? 11 : 12,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              Switch(
                value: _isNameEnabled,
                onChanged: (val) {
                  setState(() => _isNameEnabled = val);
                },
                activeThumbColor: AppColors.goldLight.inTheme(
                  context,
                  LightColors.gold,
                ),
                activeTrackColor: AppColors.goldLight
                    .inTheme(context, LightColors.gold)
                    .withValues(alpha: 0.35),
                inactiveThumbColor: const Color(
                  0xFF64748B,
                ).inTheme(context, LightColors.secondaryText),
                inactiveTrackColor: const Color(
                  0xFF1E2838,
                ).inTheme(context, LightColors.secondarySurface),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildOrderSummaryCard(
    List<OrderItemModel> items,
    double subtotal,
    double serviceCharge,
    double total,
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
            children: [
              AppText(
                "Order Summary",
                style: AppFonts.boldSubTitleWhite18
                    .inTheme(context, LightColors.text)
                    .copyWith(fontSize: isSmall ? 14 : 16),
              ),
              const SizedBox(width: 10),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: const Color(
                    0xFF2A2318,
                  ).inTheme(context, LightColors.secondarySurface),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: AppColors.goldLight
                        .inTheme(context, LightColors.gold)
                        .withValues(alpha: 0.3),
                  ),
                ),
                child: AppText(
                  "${items.length} items",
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
          const SizedBox(height: 16),
          if (items.isEmpty)
            Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Center(
                child: AppText(
                  "No items in order",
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
              itemCount: items.length,
              separatorBuilder: (context, index) => const SizedBox(height: 14),
              itemBuilder: (context, index) {
                final item = items[index];
                return Row(
                  children: [
                    Stack(
                      clipBehavior: Clip.none,
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: CachedNetworkImage(
                            imageUrl: item.mealImage,
                            width: isSmall ? 44 : 52,
                            height: isSmall ? 44 : 52,
                            fit: BoxFit.cover,
                            placeholder: (context, url) => Container(
                              width: isSmall ? 44 : 52,
                              height: isSmall ? 44 : 52,
                              color: const Color(
                                0xFF1E2838,
                              ).inTheme(context, LightColors.secondarySurface),
                            ),
                            errorWidget: (context, url, error) => Image.asset(
                              "${AppAssets.path}placeholder_img.png",
                              width: isSmall ? 44 : 52,
                              height: isSmall ? 44 : 52,
                              fit: BoxFit.cover,
                            ),
                          ),
                        ),
                        Positioned(
                          bottom: 2,
                          right: 2,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 4,
                              vertical: 1,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFF0F1722)
                                  .inTheme(
                                    context,
                                    LightColors.secondarySurface,
                                  )
                                  .withValues(alpha: 0.9),
                              borderRadius: BorderRadius.circular(4),
                              border: Border.all(
                                color: AppColors.goldLight
                                    .inTheme(context, LightColors.gold)
                                    .withValues(alpha: 0.6),
                              ),
                            ),
                            child: AppText(
                              "${item.quantity}x",
                              style: TextStyle(
                                color: AppColors.goldLight.inTheme(
                                  context,
                                  LightColors.goldText,
                                ),
                                fontSize: 9,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item.mealName,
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
                          if (item.optionsLabel.isNotEmpty) ...[
                            const SizedBox(height: 2),
                            Text(item.optionsLabel, maxLines: 1, overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 11, color: Colors.grey)),
                          ],
                          if (item.specialNotes != null)
                            Text('Note: ${item.specialNotes}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11, color: Colors.orangeAccent)),
                          const SizedBox(height: 2),
                          AppText(
                            "Freshly prepared",
                            style: TextStyle(
                              color: const Color(
                                0xFF64748B,
                              ).inTheme(context, LightColors.secondaryText),
                              fontSize: 12,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    AppText(
                      "\$${(item.unitPrice * item.quantity).toStringAsFixed(2)}",
                      style: TextStyle(
                        color: Colors.white.inTheme(context, LightColors.text),
                        fontSize: isSmall ? 13 : 14,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                );
              },
            ),
          Divider(
            color: const Color(
              0xFF1E293B,
            ).inTheme(context, LightColors.secondarySurface),
            height: 26,
          ),
          // Breakdown
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              AppText(
                "Subtotal",
                style: TextStyle(
                  color: const Color(
                    0xFF94A3B8,
                  ).inTheme(context, LightColors.secondaryText),
                  fontSize: 13,
                ),
              ),
              AppText(
                "\$${subtotal.toStringAsFixed(2)}",
                style: TextStyle(
                  color: Colors.white.inTheme(context, LightColors.text),
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  AppText(
                    "Service Charge",
                    style: TextStyle(
                      color: const Color(
                        0xFF94A3B8,
                      ).inTheme(context, LightColors.secondaryText),
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 5,
                      vertical: 1,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(
                        0xFF3B1E0C,
                      ).inTheme(context, LightColors.secondarySurface),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: AppText(
                      "10%",
                      style: TextStyle(
                        color: const Color(
                          0xFFF97316,
                        ).inTheme(context, LightColors.warning),
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
              AppText(
                "\$${serviceCharge.toStringAsFixed(2)}",
                style: TextStyle(
                  color: Colors.white.inTheme(context, LightColors.text),
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              AppText(
                "Table VAT (Included)",
                style: TextStyle(
                  color: const Color(
                    0xFF94A3B8,
                  ).inTheme(context, LightColors.secondaryText),
                  fontSize: 13,
                ),
              ),
              AppText(
                "\$0.00",
                style: TextStyle(
                  color: Colors.white.inTheme(context, LightColors.text),
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          Divider(
            color: const Color(
              0xFF1E293B,
            ).inTheme(context, LightColors.secondarySurface),
            height: 24,
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              AppText(
                "TOTAL AMOUNT",
                style: TextStyle(
                  color: Colors.white.inTheme(context, LightColors.text),
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 0.5,
                ),
              ),
              AppText(
                "\$${total.toStringAsFixed(2)}",
                style: TextStyle(
                  color: AppColors.goldLight.inTheme(
                    context,
                    LightColors.goldText,
                  ),
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildPaymentOption({
    required PaymentMethod method,
    required IconData icon,
    required String title,
    required String subtitle,
    String? badgeText,
    bool isSmall = false,
  }) {
    final isSelected = _selectedPaymentMethod == method;
    return InkWell(
      onTap: () {
        setState(() => _selectedPaymentMethod = method);
      },
      borderRadius: BorderRadius.circular(16),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: EdgeInsets.symmetric(
          horizontal: isSmall ? 12 : 16,
          vertical: isSmall ? 12 : 14,
        ),
        decoration: BoxDecoration(
          color: const Color(0xFF141C28).inTheme(context, LightColors.surface),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isSelected
                ? AppColors.goldLight.inTheme(context, LightColors.gold)
                : const Color(0xFF1F293B).inTheme(context, LightColors.border),
            width: isSelected ? 1.5 : 1.0,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: isSmall ? 34 : 40,
              height: isSmall ? 34 : 40,
              decoration: BoxDecoration(
                color: const Color(
                  0xFF1E2536,
                ).inTheme(context, LightColors.secondarySurface),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(
                icon,
                color: isSelected
                    ? AppColors.goldLight.inTheme(context, LightColors.goldText)
                    : const Color(
                        0xFF94A3B8,
                      ).inTheme(context, LightColors.secondaryText),
                size: isSmall ? 18 : 20,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: AppText(
                          title,
                          style: TextStyle(
                            color: Colors.white.inTheme(
                              context,
                              LightColors.text,
                            ),
                            fontSize: isSmall ? 13 : 14,
                            fontWeight: FontWeight.bold,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (badgeText != null) ...[
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 5,
                            vertical: 1.5,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(
                              0xFF263244,
                            ).inTheme(context, LightColors.border),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: AppText(
                            badgeText,
                            style: TextStyle(
                              color: const Color(
                                0xFF94A3B8,
                              ).inTheme(context, LightColors.secondaryText),
                              fontSize: 9,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 2),
                  AppText(
                    subtitle,
                    style: TextStyle(
                      color: const Color(
                        0xFF64748B,
                      ).inTheme(context, LightColors.secondaryText),
                      fontSize: isSmall ? 11 : 12,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Container(
              width: 22,
              height: 22,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: isSelected
                      ? AppColors.goldLight.inTheme(context, LightColors.gold)
                      : const Color(
                          0xFF334155,
                        ).inTheme(context, LightColors.border),
                  width: 2,
                ),
              ),
              child: isSelected
                  ? Center(
                      child: Container(
                        width: 10,
                        height: 10,
                        decoration: BoxDecoration(
                          color: AppColors.goldLight.inTheme(
                            context,
                            LightColors.gold,
                          ),
                          shape: BoxShape.circle,
                        ),
                      ),
                    )
                  : null,
            ),
          ],
        ),
      ),
    );
  }
}
