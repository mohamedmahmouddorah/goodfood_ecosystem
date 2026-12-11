import 'package:goodfood_ecosystem/core/theme/light_colors.dart';
import 'package:goodfood_ecosystem/core/widgets/app_snack_bar.dart';
import 'package:goodfood_ecosystem/core/localization/goodfood_localizations.dart';
import 'package:flutter/material.dart';
import 'package:goodfood_ecosystem/features/chef_bot/chef_bot_overlay.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:goodfood_ecosystem/core/constants/app_colors.dart';
import 'package:goodfood_ecosystem/core/constants/app_fonts.dart';
import 'package:goodfood_ecosystem/features/customer_order_management/presentation/view/checkout_view.dart';
import 'package:goodfood_ecosystem/features/customer_order_management/presentation/view_model/cart_cubit.dart';
import 'package:goodfood_ecosystem/features/customer_order_management/presentation/view_model/cart_state.dart';
import 'package:goodfood_ecosystem/features/customer_order_management/presentation/view_model/customer_order_cubit.dart';
import 'package:goodfood_ecosystem/features/customer_order_management/presentation/view_model/customer_order_state.dart';
import 'package:goodfood_ecosystem/features/customer_order_management/presentation/widgets/cart_item.dart';
import 'package:goodfood_ecosystem/features/menu/data/repositories/menu_repository.dart';

class CartView extends StatefulWidget {
  const CartView({super.key, this.repository});

  final MenuRepository? repository;

  @override
  State<CartView> createState() => _CartViewState();
}

class _CartViewState extends State<CartView> {
  final _notes = TextEditingController();

  @override
  void dispose() {
    _notes.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final orderCubit = context.read<CustomerOrderCubit>();
    final cartCubit = context.read<CartCubit>();

    return MultiBlocListener(
      listeners: [
        BlocListener<CartCubit, CartState>(
          listener: (context, state) {
            if (ModalRoute.of(context)?.isCurrent == false) return;
            if (state is RemoveFromCartSccessState) {
              showAppSnackBar(
                context,
                message: '${state.removedItem.mealName} deleted successfully!',
                kind: FeedbackKind.success,
              );
            } else if (state is RemoveFromCartFailState) {
              showAppSnackBar(
                context,
                message: state.msg,
                kind: FeedbackKind.error,
              );
            }
          },
        ),
        BlocListener<CustomerOrderCubit, CustomerOrderState>(
          listener: (context, state) async {
            if (ModalRoute.of(context)?.isCurrent == false) return;
            if (state is PlaceOrderSuccessState) {
              _notes.clear();
              // Place Order is the point at which the order is created.
              // Clear the local cart now, without waiting for payment.
              await cartCubit.clearCart();
              if (!context.mounted) return;
              Navigator.push(
                context,
                MaterialPageRoute(
                  settings: const ChefBotCustomerRoute(),
                  builder: (_) => MultiBlocProvider(
                    providers: [
                      BlocProvider.value(
                        value: context.read<CustomerOrderCubit>(),
                      ),
                      BlocProvider.value(value: context.read<CartCubit>()),
                    ],
                    child: CheckoutView(
                      repository: widget.repository,
                      cartRepo: context.read<CartCubit>().repo,
                    ),
                  ),
                ),
              );
            }
          },
        ),
      ],
      child: BlocBuilder<CartCubit, CartState>(
        builder: (context, cartState) {
          final isCartEmpty = cartState.cartItems.isEmpty;

          return BlocBuilder<CustomerOrderCubit, CustomerOrderState>(
            builder: (context, orderState) {
              final isPlacingOrder = orderState is PlaceOrderLoadingState;

              return Scaffold(
                backgroundColor: AppColors.background.inTheme(
                  context,
                  LightColors.background,
                ),
                appBar: AppBar(
                  backgroundColor: AppColors.background.inTheme(
                    context,
                    LightColors.background,
                  ),
                  elevation: 0,
                  leading: IconButton(
                    onPressed: () {
                      Navigator.pop(context);
                    },
                    icon: Icon(
                      Icons.arrow_back,
                      color: Colors.white.inTheme(context, LightColors.text),
                      size: 28,
                    ),
                  ),
                  title: AppText(
                    "Your Cart",
                    style: AppFonts.mainTitle
                        .inTheme(context, LightColors.text)
                        .copyWith(
                          fontSize: MediaQuery.sizeOf(context).width >= 800
                              ? 32
                              : 22,
                        ),
                  ),
                  actions: [
                    
                    if (!isCartEmpty)
                      Padding(
                        padding: const EdgeInsetsDirectional.only(end: 16.0),
                        child: Center(
                          child: Container(
                            decoration: BoxDecoration(
                              border: Border.all(
                                color: const Color(
                                  0xff79747E,
                                ).inTheme(context, LightColors.border),
                                width: 1.5,
                              ),
                              borderRadius: BorderRadius.circular(15),
                              color: const Color(
                                0xff122332,
                              ).inTheme(context, LightColors.secondarySurface),
                            ),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12.0,
                              vertical: 4,
                            ),
                            child: AppText(
                              "${cartState.cartItems.length} items",
                              style: AppFonts.reqularSubTitleWhite18
                                  .inTheme(context, LightColors.text)
                                  .copyWith(
                                    color: const Color(0xff94A3B8).inTheme(
                                      context,
                                      LightColors.secondaryText,
                                    ),
                                    fontSize: 13,
                                  ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                bottomNavigationBar: isCartEmpty
                    ? null
                    : SafeArea(
                        top: false,
                        minimum: EdgeInsets.only(
                          bottom: MediaQuery.viewInsetsOf(context).bottom,
                        ),
                        child: Align(
                          alignment: Alignment.bottomCenter,
                          heightFactor: 1,
                          child: ConstrainedBox(
                            constraints: BoxConstraints(
                              maxWidth: 680,
                              maxHeight:
                                  MediaQuery.sizeOf(context).height * .52,
                            ),
                            child: Container(
                              decoration: BoxDecoration(
                                color: AppColors.cardBackground.inTheme(
                                  context,
                                  LightColors.surface,
                                ),
                                borderRadius: const BorderRadius.vertical(
                                  top: Radius.circular(24),
                                ),
                                border: Border(
                                  top: BorderSide(
                                    color: AppColors.cardBorder.inTheme(
                                      context,
                                      LightColors.border,
                                    ),
                                  ),
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withValues(alpha: .12),
                                    blurRadius: 18,
                                    offset: const Offset(0, -5),
                                  ),
                                ],
                              ),
                              child: SingleChildScrollView(
                                child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Divider(
                                    color: const Color(
                                      0xff142331,
                                    ).inTheme(context, LightColors.border),
                                    thickness: 1.5,
                                  ),
                                  _summaryRow('Subtotal', cartCubit.subTotal),
                                  const SizedBox(height: 6),
                                  _summaryRow('Tax', cartCubit.tax),
                                  Padding(
                                    padding: EdgeInsets.symmetric(
                                      horizontal: 24,
                                    ),
                                    child: Divider(
                                      color: const Color(
                                        0xff142331,
                                      ).inTheme(context, LightColors.border),
                                      thickness: 1.5,
                                    ),
                                  ),
                                  _summaryRow(
                                    'Total',
                                    cartCubit.total,
                                    isTotal: true,
                                  ),
                                  if (orderState is PlaceOrderFailState)
                                    Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 24,
                                      ),
                                      child: AppInlineFeedback(orderState.msg),
                                    ),
                                  Padding(
                                    padding: const EdgeInsets.fromLTRB(
                                      24,
                                      12,
                                      24,
                                      0,
                                    ),
                                    child: TextField(
                                      controller: _notes,
                                      minLines: 2,
                                      maxLines: 4,
                                      keyboardType: TextInputType.multiline,
                                      style: AppFonts.subTitle
                                          .inTheme(context, LightColors.text)
                                          .copyWith(fontSize: 14),
                                      decoration: InputDecoration(
                                        labelText: context.tr('Order Notes'),
                                        hintText: context.tr(
                                          'e.g. No onions in the burger',
                                        ),
                                        filled: true,
                                        fillColor: AppColors.cardBackground
                                            .inTheme(
                                              context,
                                              LightColors.surface,
                                            ),
                                        border: OutlineInputBorder(
                                          borderRadius: BorderRadius.circular(
                                            12,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                  Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 24.0,
                                      vertical: 16,
                                    ),
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        if (cartCubit.hasUnavailableItems) ...[
                                          const Padding(
                                            padding: EdgeInsets.only(bottom: 10),
                                            child: Text(
                                              'Remove unavailable meals before placing your order.',
                                              textAlign: TextAlign.center,
                                              style: TextStyle(
                                                color: Color(0xFFEF4444),
                                                fontSize: 12,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          ),
                                        ],
                                        ElevatedButton(
                                      onPressed: isPlacingOrder || cartCubit.hasUnavailableItems
                                          ? null
                                          : () async {
                                              clearAppSnackBars(context);
                                              final validated = await cartCubit.refreshCartFromMenu();
                                              if (!context.mounted) return;
                                              if (!validated) {
                                                showAppSnackBar(
                                                  context,
                                                  message: 'Could not verify the latest menu. Check your connection and try again.',
                                                  kind: FeedbackKind.error,
                                                );
                                                return;
                                              }
                                              if (cartCubit.hasUnavailableItems) {
                                                showAppSnackBar(
                                                  context,
                                                  message: 'Remove unavailable meals before placing your order.',
                                                  kind: FeedbackKind.error,
                                                );
                                                return;
                                              }
                                              await orderCubit.placeOrder(
                                                cartCubit.cartItems,
                                                cartCubit.subTotal,
                                                cartCubit.total,
                                                cartCubit.tax,
                                                notes: _notes.text,
                                              );
                                            },
                                      style: ElevatedButton.styleFrom(
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(
                                            15,
                                          ),
                                        ),
                                        backgroundColor: AppColors.goldDark
                                            .inTheme(context, LightColors.gold),
                                        disabledBackgroundColor: AppColors
                                            .goldDark
                                            .inTheme(context, LightColors.gold)
                                            .withValues(alpha: 0.6),
                                        shadowColor: AppColors.goldDark
                                            .inTheme(context, LightColors.gold)
                                            .withValues(alpha: 0.5),
                                        elevation: 10,
                                        minimumSize: const Size(
                                          double.infinity,
                                          56,
                                        ),
                                      ),
                                      child: isPlacingOrder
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
                                              mainAxisAlignment:
                                                  MainAxisAlignment.center,
                                              children: [
                                                AppText(
                                                  "Place Order",
                                                  style: AppFonts.subTitle
                                                      .inTheme(
                                                        context,
                                                        LightColors
                                                            .secondaryText,
                                                      )
                                                      .copyWith(
                                                        color: Colors.black
                                                            .inTheme(
                                                              context,
                                                              LightColors
                                                                  .onGold,
                                                            ),
                                                        fontWeight:
                                                            FontWeight.bold,
                                                      ),
                                                ),
                                                const SizedBox(width: 8),
                                                Icon(
                                                  Icons.arrow_forward,
                                                  color: Colors.black.inTheme(
                                                    context,
                                                    LightColors.onGold,
                                                  ),
                                                  size: 24,
                                                ),
                                              ],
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
                      ),
                body: Stack(
                  fit: StackFit.expand,
                  children: [
                    if (isCartEmpty)
                      _buildEmptyCartView(context)
                    else
                      Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 680),
                          child: Column(
                            children: [
                              Padding(
                                padding: const EdgeInsets.fromLTRB(20, 10, 20, 4),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: AppText(
                                        'Your items',
                                        style: AppFonts.boldSubTitleWhite18
                                            .inTheme(context, LightColors.text)
                                            .copyWith(fontSize: 17),
                                      ),
                                    ),
                                    Text(
                                      '${cartState.cartItems.fold<int>(0, (sum, item) => sum + item.quantity)} pieces',
                                      style: TextStyle(
                                        color: const Color(0xff94A3B8).inTheme(
                                          context,
                                          LightColors.secondaryText,
                                        ),
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Expanded(
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 20.0,
                                  ),
                                  child: ListView.builder(
                                    padding: const EdgeInsets.only(bottom: 80),
                                    itemCount: cartState.cartItems.length,
                                    itemBuilder: (context, index) => Padding(
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 8.0,
                                      ),
                                      child: CartItem(
                                        item: cartState.cartItems[index],
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),

                    // Full-screen Loading Overlay on placing order
                    if (isPlacingOrder)
                      Container(
                        color: Colors.black.withValues(alpha: 0.7),
                        width: double.infinity,
                        height: double.infinity,
                        child: Center(
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 28,
                              vertical: 24,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(
                                0xFF141C28,
                              ).inTheme(context, LightColors.surface),
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(
                                color: AppColors.goldLight
                                    .inTheme(context, LightColors.gold)
                                    .withValues(alpha: 0.35),
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: AppColors.goldLight
                                      .inTheme(context, LightColors.gold)
                                      .withValues(alpha: 0.15),
                                  blurRadius: 28,
                                  spreadRadius: 4,
                                ),
                              ],
                            ),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                SizedBox(
                                  width: 48,
                                  height: 48,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 3.5,
                                    color: AppColors.goldLight.inTheme(
                                      context,
                                      LightColors.goldText,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 18),
                                AppText(
                                  "Placing your order...",
                                  style: AppFonts.boldSubTitleWhite18
                                      .inTheme(context, LightColors.text)
                                      .copyWith(
                                        fontSize: 16,
                                        color: Colors.white.inTheme(
                                          context,
                                          LightColors.text,
                                        ),
                                      ),
                                ),
                                const SizedBox(height: 6),
                                AppText(
                                  "Please wait a moment",
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: const Color(0xFF94A3B8).inTheme(
                                      context,
                                      LightColors.secondaryText,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }

  Widget _summaryRow(String label, double amount, {bool isTotal = false}) {
    final caption = AppFonts.reqularSubTitleWhite18
        .inTheme(context, LightColors.text)
        .copyWith(
          color: const Color(
            0xff94A3B8,
          ).inTheme(context, LightColors.secondaryText),
          fontSize: isTotal ? 18 : 15,
        );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Row(
        children: [
          Expanded(child: AppText(label, style: caption)),
          const SizedBox(width: 12),
          Flexible(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    '\$${amount.toStringAsFixed(2)}',
                    textDirection: TextDirection.ltr,
                    style: isTotal
                        ? AppFonts.boldSubTitleWhite18
                              .inTheme(context, LightColors.text)
                              .copyWith(fontSize: 24, height: 1)
                        : AppFonts.reqularSubTitleWhite18
                              .inTheme(context, LightColors.text)
                              .copyWith(fontSize: 15),
                  ),
                ),
                if (isTotal)
                  AppText(
                    'Incl. all taxes',
                    textAlign: TextAlign.end,
                    style: caption.copyWith(fontSize: 11),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyCartView(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 32.0, vertical: 24.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // Modern glowing cart circle
            Container(
              width: 120,
              height: 120,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const Color(
                  0xFF131B26,
                ).inTheme(context, LightColors.secondarySurface),
                border: Border.all(
                  color: AppColors.goldLight
                      .inTheme(context, LightColors.gold)
                      .withValues(alpha: 0.35),
                  width: 2,
                ),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.goldLight
                        .inTheme(context, LightColors.gold)
                        .withValues(alpha: 0.15),
                    blurRadius: 36,
                    spreadRadius: 6,
                  ),
                ],
              ),
              child: Center(
                child: Icon(
                  Icons.shopping_bag_outlined,
                  size: 54,
                  color: AppColors.goldLight.inTheme(
                    context,
                    LightColors.goldText,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 28),
            AppText(
              "Your Cart is Empty",
              style: AppFonts.mainTitle
                  .inTheme(context, LightColors.text)
                  .copyWith(fontSize: 24, fontWeight: FontWeight.bold),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 12),
            AppText(
              "Looks like you haven't added anything to your cart yet.\nExplore our delicious menu and find your favorite meal!",
              style: AppFonts.reqularSubTitleWhite18
                  .inTheme(context, LightColors.text)
                  .copyWith(
                    fontSize: 14,
                    color: const Color(
                      0xFF94A3B8,
                    ).inTheme(context, LightColors.secondaryText),
                    height: 1.5,
                  ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 36),
            ElevatedButton(
              onPressed: () {
                if (Navigator.canPop(context)) {
                  Navigator.pop(context);
                } else {
                  Navigator.pushReplacementNamed(context, '/menu');
                }
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.goldDark.inTheme(
                  context,
                  LightColors.gold,
                ),
                minimumSize: const Size(220, 52),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                elevation: 8,
                shadowColor: AppColors.goldDark
                    .inTheme(context, LightColors.gold)
                    .withValues(alpha: 0.4),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.restaurant_menu,
                    color: Colors.black.inTheme(context, LightColors.onGold),
                    size: 22,
                  ),
                  const SizedBox(width: 10),
                  AppText(
                    "Start Shopping",
                    style: AppFonts.subTitle
                        .inTheme(context, LightColors.secondaryText)
                        .copyWith(
                          color: Colors.black.inTheme(
                            context,
                            LightColors.onGold,
                          ),
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
