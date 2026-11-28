import 'package:goodfood_ecosystem/core/theme/light_colors.dart';
import 'package:goodfood_ecosystem/core/widgets/language_toggle.dart';
import 'package:goodfood_ecosystem/core/localization/goodfood_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_snack_bar.dart';
import '../../data/models/meal_model.dart';
import '../../data/repositories/menu_repository.dart';
import '../view_model/menu_management_cubit.dart';
import '../view_model/menu_management_state.dart';
import '../widgets/admin_meal_tile.dart';
import '../widgets/category_chips.dart';
import '../widgets/menu_message.dart';
import '../widgets/menu_palette.dart';
import 'add_edit_meal_screen.dart';

class MenuManagementScreen extends StatelessWidget {
  const MenuManagementScreen({
    super.key,
    required this.repository,
    this.existingCubit,
  });

  final MenuRepository repository;
  final MenuManagementCubit? existingCubit;

  @override
  Widget build(BuildContext context) {
    final cubit = existingCubit;
    if (cubit != null) {
      return BlocProvider.value(
        value: cubit,
        child: const _MenuManagementView(),
      );
    }
    return BlocProvider(
      create: (_) => MenuManagementCubit(repository)..watch(),
      child: const _MenuManagementView(),
    );
  }
}

class _MenuManagementView extends StatelessWidget {
  const _MenuManagementView();

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 480;
        final veryNarrow = constraints.maxWidth < 220;
        final horizontalPadding = veryNarrow ? 10.0 : 16.0;

        return BlocListener<MenuManagementCubit, MenuManagementState>(
          listenWhen: (previous, current) => current.message != null,
          listener: (context, state) {
            if (ModalRoute.of(context)?.isCurrent == false) return;
            showAppSnackBar(
              context,
              message: state.message!,
              kind: FeedbackKind.warning,
            );
          },
          child: Scaffold(
            backgroundColor: MenuPalette.bg.inTheme(
              context,
              LightColors.background,
            ),
            appBar: AppBar(
              backgroundColor: MenuPalette.bg.inTheme(
                context,
                LightColors.background,
              ),
              foregroundColor: Colors.white.inTheme(context, LightColors.text),
              title: AppText(
                veryNarrow ? 'Products' : 'Customer Menu Products',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              actions: [
                const LanguageToggle(),
                if (!compact)
                  Padding(
                    padding: const EdgeInsetsDirectional.only(end: 12),
                    child: _addProductButton(context),
                  )
                else if (veryNarrow)
                  IconButton(
                    tooltip: context.tr('Add product'),
                    onPressed: () => _openEditor(context),
                    icon: const Icon(Icons.add),
                  ),
              ],
            ),
            body: BlocBuilder<MenuManagementCubit, MenuManagementState>(
              builder: (context, state) {
                if (state.status == ManagementStatus.loading) {
                  return Center(
                    child: CircularProgressIndicator(
                      color: MenuPalette.gold.inTheme(
                        context,
                        LightColors.goldText,
                      ),
                    ),
                  );
                }
                if (state.status == ManagementStatus.failure) {
                  return MenuMessage(
                    icon: Icons.wifi_off_outlined,
                    message: state.loadError ?? 'Could not load meals.',
                    actionLabel: 'Try again',
                    onAction: context.read<MenuManagementCubit>().watch,
                  );
                }
                return Column(
                  children: [
                    if (compact && !veryNarrow) ...[
                      Padding(
                        padding: EdgeInsets.fromLTRB(
                          horizontalPadding,
                          8,
                          horizontalPadding,
                          0,
                        ),
                        child: SizedBox(
                          width: double.infinity,
                          child: _addProductButton(context),
                        ),
                      ),
                      const SizedBox(height: 8),
                    ] else
                      const SizedBox(height: 8),
                    Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: horizontalPadding,
                      ),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 728),
                        child: TextField(
                          key: const ValueKey('admin-product-search'),
                          onChanged: context.read<MenuManagementCubit>().search,
                          style: TextStyle(
                            color: Colors.white.inTheme(
                              context,
                              LightColors.text,
                            ),
                          ),
                          decoration: InputDecoration(
                            hintText: context.tr(
                              veryNarrow ? 'Search...' : 'Search products...',
                            ),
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
                            prefixIconConstraints: veryNarrow
                                ? const BoxConstraints(
                                    minWidth: 40,
                                    minHeight: 48,
                                  )
                                : null,
                            filled: true,
                            fillColor: MenuPalette.surface.inTheme(
                              context,
                              LightColors.surface,
                            ),
                            contentPadding: const EdgeInsets.symmetric(
                              vertical: 12,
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
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 728),
                        child: Padding(
                          padding: EdgeInsets.symmetric(
                            horizontal: horizontalPadding,
                          ),
                          child: _VisibilityFilters(
                            selected: state.visibilityFilter,
                            onSelected: context
                                .read<MenuManagementCubit>()
                                .selectVisibilityFilter,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    CategoryChips(
                      selected: state.category,
                      onSelected: context
                          .read<MenuManagementCubit>()
                          .selectCategory,
                    ),
                    const SizedBox(height: 8),
                    Expanded(
                      child: state.visible.isEmpty
                          ? MenuMessage(
                              icon: Icons.restaurant_menu,
                              message:
                                  state.searchQuery.trim().isNotEmpty ||
                                      state.visibilityFilter !=
                                          MealVisibilityFilter.all ||
                                      state.category != null
                                  ? 'No products match these filters.'
                                  : 'No products yet. Connect to Firebase to refresh, or add a product below.',
                              actionLabel: state.meals.isEmpty
                                  ? 'Refresh'
                                  : null,
                              onAction: state.meals.isEmpty
                                  ? context.read<MenuManagementCubit>().watch
                                  : null,
                            )
                          : Center(
                              child: ConstrainedBox(
                                constraints: const BoxConstraints(
                                  maxWidth: 760,
                                ),
                                child: ListView.separated(
                                  padding: EdgeInsets.fromLTRB(
                                    horizontalPadding,
                                    0,
                                    horizontalPadding,
                                    12,
                                  ),
                                  itemCount: state.visible.length,
                                  separatorBuilder: (_, _) =>
                                      const SizedBox(height: 8),
                                  itemBuilder: (context, index) =>
                                      _mealTile(context, state.visible[index]),
                                ),
                              ),
                            ),
                    ),
                  ],
                );
              },
            ),
          ),
        );
      },
    );
  }

  Widget _addProductButton(BuildContext context) => AppButton(
    onPressed: () => _openEditor(context),
    icon: Icons.add,
    foregroundColor: Colors.black.inTheme(context, LightColors.onGold),
    backgroundColor: MenuPalette.gold.inTheme(context, LightColors.gold),
    minimumHeight: 44,
    child: const AppText(
      'Add product',
      style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
    ),
  );

  Widget _mealTile(BuildContext context, MealModel meal) {
    return AdminMealTile(
      meal: meal,
      onTap: () => _openEditor(context, meal),
      onToggle: (value) =>
          context.read<MenuManagementCubit>().toggle(meal.id, value),
      onDelete: () => _confirmDelete(context, meal),
    );
  }

  void _openEditor(BuildContext context, [MealModel? meal]) {
    final cubit = context.read<MenuManagementCubit>();
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => BlocProvider.value(
          value: cubit,
          child: AddEditMealScreen(meal: meal),
        ),
      ),
    );
  }

  Future<void> _confirmDelete(BuildContext context, MealModel meal) async {
    final shouldDelete = await showDialog<bool>(
      useRootNavigator: false,
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: MenuPalette.surface.inTheme(
          context,
          LightColors.surface,
        ),
        title: AppText(
          'Delete meal?',
          style: TextStyle(
            color: Colors.white.inTheme(context, LightColors.text),
          ),
        ),
        content: AppText(
          'This will permanently remove ${meal.name}.',
          style: TextStyle(
            color: MenuPalette.muted.inTheme(
              context,
              LightColors.secondaryText,
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const AppText('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: AppText(
              'Delete',
              style: TextStyle(
                color: Colors.redAccent.inTheme(context, LightColors.error),
              ),
            ),
          ),
        ],
      ),
    );
    if (shouldDelete == true && context.mounted) {
      final result = await context.read<MenuManagementCubit>().delete(meal.id);
      if (context.mounted && result == MealSaveResult.saved) {
        showAppSnackBar(
          context,
          message: 'Meal deleted successfully.',
          kind: FeedbackKind.success,
        );
      }
    }
  }
}

class _VisibilityFilters extends StatelessWidget {
  const _VisibilityFilters({required this.selected, required this.onSelected});

  final MealVisibilityFilter selected;
  final ValueChanged<MealVisibilityFilter> onSelected;

  @override
  Widget build(BuildContext context) {
    const filters = [
      (MealVisibilityFilter.all, 'All products'),
      (MealVisibilityFilter.visible, 'Visible'),
      (MealVisibilityFilter.hidden, 'Hidden'),
    ];
    final chips = [
      for (final (filter, label) in filters)
        ChoiceChip(
          key: ValueKey('visibility-filter-${filter.name}'),
          label: AppText(label),
          selected: selected == filter,
          onSelected: (_) => onSelected(filter),
          showCheckmark: false,
          labelStyle: TextStyle(
            color: selected == filter
                ? Colors.black.inTheme(context, LightColors.onGold)
                : MenuPalette.muted.inTheme(context, LightColors.secondaryText),
          ),
          selectedColor: MenuPalette.gold.inTheme(
            context,
            LightColors.goldText,
          ),
          backgroundColor: MenuPalette.surface.inTheme(
            context,
            LightColors.surface,
          ),
          side: BorderSide(
            color: selected == filter
                ? MenuPalette.gold.inTheme(context, LightColors.goldText)
                : MenuPalette.border.inTheme(context, LightColors.border),
          ),
        ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 320) {
          return SizedBox(
            height: 48,
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (var index = 0; index < chips.length; index++) ...[
                    if (index > 0) const SizedBox(width: 8),
                    chips[index],
                  ],
                ],
              ),
            ),
          );
        }
        return Wrap(
          alignment: WrapAlignment.center,
          spacing: 8,
          runSpacing: 4,
          children: chips,
        );
      },
    );
  }
}
