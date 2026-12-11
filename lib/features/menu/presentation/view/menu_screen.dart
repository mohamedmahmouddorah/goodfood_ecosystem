import 'package:goodfood_ecosystem/core/theme/light_colors.dart';
import 'package:goodfood_ecosystem/core/widgets/app_snack_bar.dart';
import 'package:goodfood_ecosystem/core/localization/goodfood_localizations.dart';
import 'package:flutter/material.dart';
import 'package:goodfood_ecosystem/features/chef_bot/chef_bot_overlay.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:goodfood_ecosystem/core/constants/app_fonts.dart';
import 'package:goodfood_ecosystem/features/customer_order_management/data/repositry/cart_repo.dart';
import 'package:goodfood_ecosystem/features/customer_order_management/presentation/view/cart_view.dart';
import 'package:goodfood_ecosystem/features/customer_order_management/presentation/view_model/cart_cubit.dart';
import 'package:goodfood_ecosystem/features/customer_order_management/presentation/view_model/cart_state.dart';
import 'package:goodfood_ecosystem/features/customer_order_management/presentation/view_model/customer_order_cubit.dart';

import '../../../../core/widgets/app_bottom_navigation_bar.dart';
import '../../data/models/meal_model.dart';
import '../../data/repositories/menu_repository.dart';
import '../view_model/menu_cubit.dart';
import '../view_model/menu_state.dart';
import '../widgets/meal_card.dart';
import '../widgets/menu_message.dart';
import '../widgets/menu_palette.dart';
import '../widgets/meal_customization_picker.dart';
import '../../../customer_profile/presentation/view/customer_profile_screen.dart';
import 'meal_details_screen.dart';
import '../../../orders/presentation/navigation/customer_orders_navigation.dart';
import '../../../notifications/data/models/app_notification.dart';
import '../../../notifications/presentation/widgets/notification_bell_button.dart';
import 'menu_management_screen.dart';

class MenuScreen extends StatelessWidget {
  const MenuScreen({
    super.key,
    required this.repository,
    required this.repo,
    this.customerOrderCubit,
  });

  final MenuRepository repository;
  final CartRepo repo;
  final CustomerOrderCubit? customerOrderCubit;

  @override
  Widget build(BuildContext context) {
    final menu = MultiBlocProvider(
      providers: [
        BlocProvider(create: (_) => MenuCubit(repository)..load()),
        BlocProvider(create: (_) => CartCubit(repo: repo, menuRepository: repository)..loadCartData()),
      ],
      child: ChefBotCartScope(child: _MenuView(repository: repository)),
    );

    // Keep the customer-order cubit inside the menu route's own provider scope.
    // This prevents _CartButton from depending on an ancestor route's provider.
    if (customerOrderCubit != null) {
      return BlocProvider<CustomerOrderCubit>.value(
        value: customerOrderCubit!,
        child: menu,
      );
    }

    return BlocProvider<CustomerOrderCubit>(
      create: (_) => CustomerOrderCubit(),
      child: menu,
    );
  }
}

class _MenuView extends StatefulWidget {
  const _MenuView({required this.repository});

  final MenuRepository repository;

  @override
  State<_MenuView> createState() => _MenuViewState();
}

class _MenuViewState extends State<_MenuView> {
  final _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<CartCubit, CartState>(
      listener: (context, state) {
        if (state is AddToCartFailState) {
          showAppSnackBar(
            context,
            message: state.msg,
            kind: FeedbackKind.error,
          );
        } else if (state is AddToCartSuccessState) {
          showAppSnackBar(
            context,
            message: '${state.item.mealName} added successfully!',
            kind: FeedbackKind.success,
          );
        }
      },
      child: Scaffold(
        backgroundColor: MenuPalette.bg.inTheme(
          context,
          LightColors.background,
        ),
        body: LayoutBuilder(
          builder: (context, layout) {
            final useSideNavigation = layout.maxWidth >= 1000;
            final menuContent = BlocBuilder<MenuCubit, MenuState>(
              builder: (context, state) => CustomScrollView(
                slivers: [
                  SliverToBoxAdapter(
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 1600),
                        child: Padding(
                          padding: EdgeInsets.fromLTRB(
                            layout.maxWidth >= 1400 ? 48 : 28,
                            4,
                            layout.maxWidth >= 1400 ? 48 : 28,
                            14,
                          ),
                          child: TextField(
                            controller: _searchController,
                            onChanged: context.read<MenuCubit>().search,
                            style: TextStyle(
                              color: Colors.white.inTheme(
                                context,
                                LightColors.text,
                              ),
                            ),
                            decoration: InputDecoration(
                              hintText: context.tr('Search meals'),
                              hintStyle: TextStyle(
                                color: MenuPalette.muted.inTheme(
                                  context,
                                  LightColors.secondaryText,
                                ),
                              ),
                              prefixIcon: Icon(
                                Icons.search,
                                color: MenuPalette.muted.inTheme(
                                  context,
                                  LightColors.secondaryText,
                                ),
                              ),
                              filled: true,
                              fillColor: MenuPalette.surface.inTheme(
                                context,
                                LightColors.surface,
                              ),
                              contentPadding: EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical:
                                    MediaQuery.sizeOf(context).width >= 800
                                    ? 19
                                    : 14,
                              ),
                              isDense: false,
                              suffixIcon:
                                  ValueListenableBuilder<TextEditingValue>(
                                    valueListenable: _searchController,
                                    builder: (_, value, _) => value.text.isEmpty
                                        ? const SizedBox.shrink()
                                        : IconButton(
                                            tooltip: context.tr('Clear search'),
                                            icon: const Icon(
                                              Icons.close_rounded,
                                              size: 18,
                                            ),
                                            onPressed: () {
                                              _searchController.clear();
                                              context.read<MenuCubit>().search(
                                                '',
                                              );
                                            },
                                          ),
                                  ),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(14),
                                borderSide: BorderSide(
                                  color: MenuPalette.border.inTheme(
                                    context,
                                    LightColors.border,
                                  ),
                                ),
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(14),
                                borderSide: BorderSide(
                                  color: MenuPalette.border.inTheme(
                                    context,
                                    LightColors.border,
                                  ),
                                ),
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(14),
                                borderSide: BorderSide(
                                  color: MenuPalette.gold.inTheme(
                                    context,
                                    LightColors.goldText,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                      child: _MenuFilters(
                        selectedCategory: state.category,
                        minimumRating: state.minimumRating,
                        onCategoryChanged: context.read<MenuCubit>().selectCategory,
                        onRatingChanged: context.read<MenuCubit>().selectMinimumRating,
                      ),
                    ),
                  ),
                  if (state.isRefreshing && state.meals.isNotEmpty)
                    SliverToBoxAdapter(
                      child: LinearProgressIndicator(
                        color: MenuPalette.gold.inTheme(
                          context,
                          LightColors.gold,
                        ),
                        minHeight: 2,
                        backgroundColor: MenuPalette.border.inTheme(
                          context,
                          LightColors.border,
                        ),
                      ),
                    ),
                  if (state.isFromCache ||
                      (state.error != null && state.meals.isNotEmpty))
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                        child: Center(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 1600),
                            child: Material(
                              color: MenuPalette.surface.inTheme(
                                context,
                                LightColors.surface,
                              ),
                              borderRadius: BorderRadius.circular(12),
                              child: ListTile(
                                dense: true,
                                leading: Icon(
                                  Icons.wifi_off_outlined,
                                  color: MenuPalette.gold.inTheme(
                                    context,
                                    LightColors.goldText,
                                  ),
                                ),
                                title: AppText(
                                  state.error ??
                                      'Showing saved menu while checking for updates.',
                                  style: TextStyle(
                                    color: Colors.white.inTheme(
                                      context,
                                      LightColors.text,
                                    ),
                                  ),
                                ),
                                trailing: IconButton(
                                  onPressed: context.read<MenuCubit>().load,
                                  tooltip: context.tr('Refresh menu'),
                                  icon: Icon(
                                    Icons.refresh,
                                    color: MenuPalette.gold.inTheme(
                                      context,
                                      LightColors.goldText,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  const SliverToBoxAdapter(child: SizedBox(height: 16)),
                  if (state.status == MenuStatus.loading)
                    SliverFillRemaining(
                      hasScrollBody: false,
                      child: Center(
                        child: CircularProgressIndicator(
                          color: MenuPalette.gold.inTheme(
                            context,
                            LightColors.goldText,
                          ),
                        ),
                      ),
                    )
                  else if (state.status == MenuStatus.failure)
                    SliverFillRemaining(
                      hasScrollBody: false,
                      child: MenuMessage(
                        icon: Icons.wifi_off_outlined,
                        message: state.error ?? 'Could not load meals.',
                        actionLabel: 'Try again',
                        onAction: context.read<MenuCubit>().load,
                      ),
                    )
                  else if (state.meals.isEmpty)
                    SliverFillRemaining(
                      hasScrollBody: false,
                      child: MenuMessage(
                        icon: Icons.restaurant_menu,
                        message:
                            state.query.isNotEmpty || state.category != null
                            ? 'No meals match your search.'
                            : state.isFromCache
                            ? 'No saved products. Connect to the internet to download the menu.'
                            : 'No products have been added to the menu yet.',
                      ),
                    )
                  else ...[
                    SliverLayoutBuilder(
                      builder: (context, constraints) {
                        final width = constraints.crossAxisExtent;
                        final maxGridWidth = 1600.0;
                        final sideInset = width > maxGridWidth + 32
                            ? (width - maxGridWidth) / 2
                            : 16.0;
                        final contentWidth = width - sideInset * 2;
                        final columnCount = contentWidth < 320
                            ? 1
                            : contentWidth < 1100
                            ? 2
                            : contentWidth < 1550
                            ? 3
                            : 4;
                        final cardWidth =
                            (contentWidth -
                                (columnCount - 1) *
                                    (contentWidth >= 800 ? 22 : 14)) /
                            columnCount;
                        final textScale = MediaQuery.textScalerOf(
                          context,
                        ).scale(1).clamp(1.0, 2.0);
                        final aspectRatio =
                            (cardWidth < 120
                                ? 0.68
                                : cardWidth < 190
                                ? 0.74
                                : 0.82) /
                            textScale;

                        return SliverPadding(
                          padding: EdgeInsets.fromLTRB(
                            sideInset,
                            0,
                            sideInset,
                            16,
                          ),
                          sliver: SliverGrid.builder(
                            itemCount: state.meals.length,
                            gridDelegate:
                                SliverGridDelegateWithFixedCrossAxisCount(
                                  crossAxisCount: columnCount,
                                  mainAxisSpacing: contentWidth >= 800
                                      ? 24
                                      : 14,
                                  crossAxisSpacing: contentWidth >= 800
                                      ? 22
                                      : 14,
                                  childAspectRatio: aspectRatio,
                                ),
                            itemBuilder: (context, index) {
                              final meal = state.meals[index];
                              return MealCard(
                                meal: meal,
                                onTap: () => _openMeal(context, meal),
                                onAdd: () async {
                                  final selection = await showMealCustomizationSheet(context, mealWithDefaultChoices(meal));
                                  if (!context.mounted || selection == null) return;
                                  context.read<CartCubit>().addToCart(meal, selectedOptions: selection.options, selectedPrice: selection.price);
                                },
                              );
                            },
                          ),
                        );
                      },
                    ),
                  ],
                ],
              ),
            );
            final sideNavigation = AppNavigationRail(
              items: _navigationItems(),
              selectedIndex: 1,
              onDestinationSelected: (index) =>
                  _handleNavigation(context, index),
              backgroundColor: MenuPalette.bg.inTheme(
                context,
                LightColors.background,
              ),
              indicatorColor: MenuPalette.surface.inTheme(
                context,
                LightColors.surface,
              ),
              selectedColor: MenuPalette.gold.inTheme(
                context,
                LightColors.goldText,
              ),
              unselectedColor: MenuPalette.muted.inTheme(
                context,
                LightColors.secondaryText,
              ),
              width: 240,
            );
            final toolbarHeight = useSideNavigation ? 104.0 : 64.0;
            final menuAppBar = SizedBox(
              height: toolbarHeight,
              child: AppBar(
                backgroundColor: MenuPalette.bg.inTheme(
                  context,
                  LightColors.background,
                ),
                foregroundColor: Colors.white.inTheme(
                  context,
                  LightColors.text,
                ),
                automaticallyImplyLeading: false,
                toolbarHeight: toolbarHeight,
                titleSpacing: useSideNavigation ? 28 : 16,
                title: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1600),
                    child: _MenuHeader(onAdminTap: () => _openAdmin(context)),
                  ),
                ),
              ),
            );

            if (useSideNavigation) {
              return SafeArea(
                child: Row(
                  textDirection: Directionality.of(context),
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    sideNavigation,
                    Expanded(
                      child: Column(
                        children: [
                          menuAppBar,
                          Expanded(child: menuContent),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            }

            return SafeArea(
              child: Column(
                children: [
                  menuAppBar,
                  Expanded(child: menuContent),
                ],
              ),
            );
          },
        ),
        bottomNavigationBar: MediaQuery.sizeOf(context).width >= 1000
            ? null
            : AppBottomNavigationBar(
                items: _navigationItems(),
                selectedIndex: 1,
                onDestinationSelected: (index) =>
                    _handleNavigation(context, index),
                backgroundColor: MenuPalette.bg.inTheme(
                  context,
                  LightColors.background,
                ),
                indicatorColor: MenuPalette.surface.inTheme(
                  context,
                  LightColors.surface,
                ),
                selectedColor: MenuPalette.gold.inTheme(
                  context,
                  LightColors.goldText,
                ),
                unselectedColor: MenuPalette.muted.inTheme(
                  context,
                  LightColors.secondaryText,
                ),
              ),
      ),
    );
  }

  List<AppNavigationItem> _navigationItems() => const [
    AppNavigationItem(label: 'Profile', icon: Icons.person_outline),
    AppNavigationItem(label: 'Menu', icon: Icons.restaurant_menu_outlined),
    AppNavigationItem(label: 'Orders', icon: Icons.receipt_long_outlined),
  ];

  void _handleNavigation(BuildContext context, int index) {
    if (index == 0) openCustomerProfile(context);
    if (index == 2) openCustomerOrders(context);
  }

  void _openMeal(BuildContext context, MealModel meal) {
    Navigator.of(context).push(
      PageRouteBuilder<void>(
        settings: const ChefBotCustomerRoute(),
        transitionDuration: const Duration(milliseconds: 180),
        reverseTransitionDuration: const Duration(milliseconds: 150),
        pageBuilder: (_, _, _) => MealDetailsScreen(
          meal: mealWithDefaultChoices(meal),
          onAdd: (selection) {
            context.read<CartCubit>().addToCart(meal, selectedOptions: selection.options, selectedPrice: selection.price);
            Navigator.of(context).pop();
          },
        ),
        transitionsBuilder: (_, animation, _, child) =>
            FadeTransition(opacity: animation, child: child),
      ),
    );
  }

  void _openAdmin(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => MenuManagementScreen(repository: widget.repository),
      ),
    );
  }
}

class _MenuFilters extends StatelessWidget {
  const _MenuFilters({
    required this.selectedCategory,
    required this.minimumRating,
    required this.onCategoryChanged,
    required this.onRatingChanged,
  });

  final MealCategory? selectedCategory;
  final double minimumRating;
  final ValueChanged<MealCategory?> onCategoryChanged;
  final ValueChanged<double> onRatingChanged;

  @override
  Widget build(BuildContext context) {
    final surface = MenuPalette.surface.inTheme(context, LightColors.surface);
    final border = MenuPalette.border.inTheme(context, LightColors.border);
    final gold = MenuPalette.gold.inTheme(context, LightColors.gold);
    final muted = MenuPalette.muted.inTheme(context, LightColors.secondaryText);
    final selectedLabel = selectedCategory?.label ?? 'All categories';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(Icons.tune_rounded, size: 18, color: gold),
            const SizedBox(width: 7),
            AppText('Filter by', style: TextStyle(
              color: Colors.white.inTheme(context, LightColors.text),
              fontWeight: FontWeight.w700, fontSize: 13,
            )),
          ],
        ),
        const SizedBox(height: 10),
        LayoutBuilder(
          builder: (context, constraints) {
            final compact = constraints.maxWidth < 520;
            final category = PopupMenuButton<String>(
              tooltip: 'Choose category',
              position: PopupMenuPosition.under,
              offset: const Offset(0, 8),
              constraints: BoxConstraints(
                minWidth: compact ? constraints.maxWidth : 190,
                maxWidth: compact ? constraints.maxWidth : 230,
                maxHeight: 270,
              ),
              color: surface,
              elevation: 12,
              surfaceTintColor: Colors.transparent,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: BorderSide(color: border.withOpacity(0.9)),
              ),
              menuPadding: const EdgeInsets.symmetric(vertical: 6),
              onSelected: (value) {
                if (value == 'all') {
                  onCategoryChanged(null);
                } else {
                  onCategoryChanged(MealCategory.values.firstWhere((item) => item.name == value));
                }
              },
              itemBuilder: (context) => [
                _categoryMenuItem(value: 'all', label: 'All categories',
                  selected: selectedCategory == null, gold: gold, muted: muted),
                ...MealCategory.values.map((category) => _categoryMenuItem(
                  value: category.name, label: category.label,
                  selected: selectedCategory == category, gold: gold, muted: muted)),
              ],
              child: Container(
                width: compact ? constraints.maxWidth : null,
                constraints: BoxConstraints(maxWidth: compact ? constraints.maxWidth : 190),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
                decoration: BoxDecoration(
                  color: surface, borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: selectedCategory == null ? border : gold),
                ),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(Icons.category_outlined, size: 16, color: gold),
                  const SizedBox(width: 6),
                  Flexible(child: AppText(selectedLabel, style: TextStyle(
                    color: Colors.white.inTheme(context, LightColors.text),
                    fontSize: 12, fontWeight: FontWeight.w600,
                  ), maxLines: 1, overflow: TextOverflow.ellipsis)),
                  const SizedBox(width: 3),
                  Icon(Icons.keyboard_arrow_down_rounded, size: 18, color: muted),
                ]),
              ),
            );
            final ratings = Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                _RatingOption(label: 'Any', value: 0, selected: minimumRating, onTap: onRatingChanged),
                _RatingOption(label: '3.0+', value: 3, selected: minimumRating, onTap: onRatingChanged),
                _RatingOption(label: '4.0+', value: 4, selected: minimumRating, onTap: onRatingChanged),
                _RatingOption(label: '4.5+', value: 4.5, selected: minimumRating, onTap: onRatingChanged),
              ],
            );
            if (compact) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(width: double.infinity, child: category),
                  const SizedBox(height: 10),
                  Row(children: [
                    Icon(Icons.star_rounded, color: const Color(0xFFFFB83F), size: 18),
                    const SizedBox(width: 5),
                    AppText('Rating', style: TextStyle(color: muted, fontSize: 12, fontWeight: FontWeight.w600)),
                  ]),
                  const SizedBox(height: 7),
                  ratings,
                ],
              );
            }
            return Row(
              children: [
                category,
                const SizedBox(width: 10),
                Container(width: 1, height: 30, color: border),
                const SizedBox(width: 10),
                Icon(Icons.star_rounded, color: const Color(0xFFFFB83F), size: 18),
                const SizedBox(width: 5),
                AppText('Rating', style: TextStyle(color: muted, fontSize: 12, fontWeight: FontWeight.w600)),
                const SizedBox(width: 8),
                Expanded(child: ratings),
              ],
            );
          },
        ),
      ],
    );
  }
}

PopupMenuItem<String> _categoryMenuItem({
  required String value,
  required String label,
  required bool selected,
  required Color gold,
  required Color muted,
}) {
  return PopupMenuItem<String>(
    value: value,
    height: 42,
    padding: const EdgeInsets.symmetric(horizontal: 12),
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: selected ? gold.withOpacity(0.14) : Colors.transparent,
        borderRadius: BorderRadius.circular(9),
      ),
      child: Row(
        children: [
          Icon(
            selected ? Icons.check_circle_rounded : Icons.circle_outlined,
            size: 16,
            color: selected ? gold : muted,
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: selected ? gold : null,
                fontSize: 13,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

class _RatingOption extends StatelessWidget {
  const _RatingOption({required this.label, required this.value, required this.selected, required this.onTap});
  final String label;
  final double value;
  final double selected;
  final ValueChanged<double> onTap;

  @override
  Widget build(BuildContext context) {
    final isSelected = selected == value;
    final gold = MenuPalette.gold.inTheme(context, LightColors.gold);
    return InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: () => onTap(value),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        decoration: BoxDecoration(
          color: isSelected ? gold : MenuPalette.surface.inTheme(context, LightColors.surface),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: isSelected ? gold : MenuPalette.border.inTheme(context, LightColors.border)),
        ),
        child: AppText(label, style: TextStyle(
          color: isSelected ? Colors.black.inTheme(context, LightColors.onGold) : Colors.white.inTheme(context, LightColors.text),
          fontSize: 11, fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
        )),
      ),
    );
  }
}

class _MenuHeader extends StatelessWidget {
  const _MenuHeader({required this.onAdminTap});
  final VoidCallback onAdminTap;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 240) {
          return Row(
            children: [
              Expanded(
                child: Text(
                  'Menu',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Colors.white.inTheme(context, LightColors.text),
                    fontSize: 16,
                  ),
                ),
              ),
              const NotificationBellButton(role: NotificationRole.customer),
              const _CartButton(),
            ],
          );
        }

        final large = constraints.maxWidth >= 800;
        return Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: MenuPalette.gold.inTheme(context, LightColors.gold),
                  width: 1.2,
                ),
              ),
              child: Icon(
                Icons.person_outline,
                color: MenuPalette.gold.inTheme(context, LightColors.goldText),
                size: 23,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'GoodFood',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: Colors.white.inTheme(context, LightColors.text),
                      fontSize: 16,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  AppText(
                    'RESTAURANT',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: MenuPalette.gold.inTheme(
                        context,
                        LightColors.goldText,
                      ),
                      fontSize: large ? 17 : 9,
                      letterSpacing: 1.2,
                    ),
                  ),
                ],
              ),
            ),
            const NotificationBellButton(role: NotificationRole.customer),
            const _CartButton(),
          ],
        );
      },
    );
  }
}

class _CartButton extends StatelessWidget {
  const _CartButton();

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        IconButton(
          onPressed: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                settings: const ChefBotCustomerRoute(),
                builder: (_) => MultiBlocProvider(
                  providers: [
                    BlocProvider.value(value: context.read<CartCubit>()),
                    BlocProvider.value(
                      value: context.read<CustomerOrderCubit>(),
                    ),
                  ],
                  child: CartView(repository: context.read<MenuCubit>().repo),
                ),
              ),
            );
          },
          tooltip: 'Cart',
          visualDensity: VisualDensity.compact,
          constraints: BoxConstraints.tightFor(
            width: MediaQuery.sizeOf(context).width >= 800 ? 48 : 36,
            height: MediaQuery.sizeOf(context).width >= 800 ? 48 : 40,
          ),
          padding: EdgeInsets.zero,
          icon: Icon(
            Icons.shopping_cart_outlined,
            color: MenuPalette.gold.inTheme(context, LightColors.goldText),
          ),
        ),
        Positioned(
          right: 0,
          bottom: 0,
          child: BlocBuilder<CartCubit, CartState>(
            builder: (context, state) {
              final numOfItems = state.cartItems.fold<int>(
                0,
                (sum, item) => sum + item.quantity,
              );

              return Text(
                '$numOfItems',
                style: AppFonts.smallGoldTiltle.inTheme(
                  context,
                  LightColors.goldText,
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
