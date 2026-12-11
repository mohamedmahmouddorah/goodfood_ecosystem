import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:goodfood_ecosystem/core/theme/light_colors.dart';
import 'package:goodfood_ecosystem/features/customer_order_management/data/models/order_item_model.dart';
import 'package:goodfood_ecosystem/features/customer_order_management/presentation/view_model/cart_cubit.dart';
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
    final title = Colors.white.inTheme(context, LightColors.text);
    final muted = MenuPalette.muted.inTheme(context, LightColors.secondaryText);
    final gold = MenuPalette.gold.inTheme(context, LightColors.goldText);
    final surface = MenuPalette.surface.inTheme(context, LightColors.surface);
    final screenWidth = MediaQuery.sizeOf(context).width;
    final compact = screenWidth < 390;
    final imageSize = screenWidth < 350 ? 68.0 : compact ? 76.0 : 104.0;

    return Container(
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: MenuPalette.border.inTheme(context, LightColors.border)),
        boxShadow: [
          BoxShadow(color: Colors.black.withValues(alpha: .16), blurRadius: 14, offset: const Offset(0, 5)),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: Stack(
          children: [
            PositionedDirectional(start: 0, top: 0, bottom: 0,
              child: Container(width: 4, color: MenuPalette.gold.inTheme(context, LightColors.gold))),
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(14, 13, 13, 13),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: imageSize, height: imageSize,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(13),
                      boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: .20), blurRadius: 9, offset: const Offset(0, 3))],
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(13),
                      child: Stack(fit: StackFit.expand, children: [
                        MealImage(url: item.mealImage, cacheWidth: compact ? 210 : 280),
                        Positioned(left: 0, right: 0, bottom: 0, child: Container(height: 25,
                          decoration: const BoxDecoration(gradient: LinearGradient(
                            begin: Alignment.topCenter, end: Alignment.bottomCenter,
                            colors: [Colors.transparent, Color(0x44000000)],
                          )))),
                      ]),
                    ),
                  ),
                  SizedBox(width: screenWidth < 350 ? 9 : 13),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Expanded(
                              child: Text(
                                item.mealName,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: title,
                                  fontSize: 15,
                                  fontWeight: FontWeight.w800,
                                  height: 1.22,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Material(
                              color: const Color(0xFFEF4444).withValues(alpha: .09),
                              borderRadius: BorderRadius.circular(10),
                              child: InkWell(
                                borderRadius: BorderRadius.circular(10),
                                onTap: () => context.read<CartCubit>().removeFromCart(item),
                                child: const SizedBox(
                                  width: 36,
                                  height: 36,
                                  child: Icon(
                                    Icons.delete_outline_rounded,
                                    color: Color(0xFFEF4444),
                                    size: 20,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        if (!item.isAvailable) ...[
                          const SizedBox(height: 5),
                          const Text(
                            'Unavailable — remove this meal to continue',
                            style: TextStyle(
                              color: Color(0xFFEF4444),
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                        if (item.optionsLabel.isNotEmpty) ...[
                          const SizedBox(height: 5),
                          Text(item.optionsLabel, maxLines: 2, overflow: TextOverflow.ellipsis,
                            style: TextStyle(color: muted, fontSize: 11, height: 1.3)),
                        ],
                        if (item.specialNotes != null && item.specialNotes!.trim().isNotEmpty) ...[
                          const SizedBox(height: 7),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
                            decoration: BoxDecoration(
                              color: gold.withValues(alpha: .10),
                              borderRadius: BorderRadius.circular(9),
                              border: Border.all(color: gold.withValues(alpha: .22)),
                            ),
                            child: Row(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Icon(Icons.edit_note_rounded, size: 15, color: gold),
                              const SizedBox(width: 4),
                              Flexible(child: Text(item.specialNotes!, maxLines: 2, overflow: TextOverflow.ellipsis,
                                style: TextStyle(color: muted, fontSize: 10, height: 1.25, fontStyle: FontStyle.italic))),
                            ]),
                          ),
                        ],
                        const SizedBox(height: 10),
                        Wrap(
                          alignment: WrapAlignment.spaceBetween,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
                              decoration: BoxDecoration(
                                color: gold.withValues(alpha: .13),
                                borderRadius: BorderRadius.circular(30),
                                border: Border.all(color: gold.withValues(alpha: .18)),
                              ),
                              child: Text(
                                '\$${(item.unitPrice * item.quantity).toStringAsFixed(2)}',
                                style: TextStyle(color: gold, fontSize: 14, fontWeight: FontWeight.w800),
                              ),
                            ),
                            ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 142),
                              child: QuatityContainer(quantityKey: quantityKey, item: item),
                            ),
                          ],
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
    );
  }
}
