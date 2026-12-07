import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:goodfood_ecosystem/core/theme/light_colors.dart';
import 'package:goodfood_ecosystem/core/widgets/app_trash_button.dart';
import 'package:goodfood_ecosystem/features/customer_order_management/data/models/order_item_model.dart';
import 'package:goodfood_ecosystem/features/customer_order_management/presentation/view_model/cart_cubit.dart';
import 'package:goodfood_ecosystem/features/customer_order_management/presentation/view_model/cart_state.dart';
import 'package:goodfood_ecosystem/features/customer_order_management/presentation/widgets/quatity_container.dart';
import 'package:goodfood_ecosystem/features/menu/presentation/widgets/meal_image.dart';
import 'package:goodfood_ecosystem/features/menu/presentation/widgets/menu_palette.dart';

class CartItem extends StatelessWidget {
  CartItem({super.key, required this.item});

  final GlobalKey<FormFieldState<int>> quantityKey =
      GlobalKey<FormFieldState<int>>();
  final OrderItemModel item;

  @override
  Widget build(BuildContext context) {
    final text = Colors.white.inTheme(context, LightColors.text);
    final muted = MenuPalette.muted.inTheme(context, LightColors.secondaryText);

    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 390;
        final image = ClipRRect(
          borderRadius: BorderRadius.circular(15),
          child: SizedBox(
            width: compact ? 76 : 104,
            height: compact ? 76 : 112,
            child: MealImage(url: item.mealImage, cacheWidth: compact ? 190 : 260),
          ),
        );

        final details = Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Text(
                      item.mealName,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: text,
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        height: 1.2,
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  AppTrashButton(
                    label: 'Remove Meal',
                    onPressed: () => context.read<CartCubit>().removeFromCart(item),
                  ),
                ],
              ),
              if (item.optionsLabel.isNotEmpty) ...[
                const SizedBox(height: 5),
                Text(
                  item.optionsLabel,
                  maxLines: compact ? 3 : 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: muted, fontSize: 11, height: 1.35),
                ),
              ],
              if (item.specialNotes != null) ...[
                const SizedBox(height: 5),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.edit_note_rounded, size: 15, color: muted),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        item.specialNotes!,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: muted,
                          fontSize: 10,
                          height: 1.3,
                          fontStyle: FontStyle.italic,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 9),
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 10,
                runSpacing: 8,
                children: [
                  Text(
                    '\$${(item.unitPrice * item.quantity).toStringAsFixed(2)}',
                    style: TextStyle(
                      color: MenuPalette.gold.inTheme(context, LightColors.goldText),
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  QuatityContainer(quantityKey: quantityKey, item: item),
                ],
              ),
            ],
          ),
        );

        return Container(
          padding: const EdgeInsets.all(13),
          decoration: BoxDecoration(
            color: MenuPalette.surface.inTheme(context, LightColors.surface),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: MenuPalette.border.inTheme(context, LightColors.border),
            ),
          ),
          child: compact
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [image, const SizedBox(width: 12), details],
                    ),
                  ],
                )
              : Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [image, const SizedBox(width: 14), details],
                ),
        );
      },
    );
  }
}
