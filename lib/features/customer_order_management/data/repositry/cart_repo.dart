import 'package:goodfood_ecosystem/features/customer_order_management/data/models/order_item_model.dart';
import 'package:hive/hive.dart';

class CartRepo {
  final Box<OrderItemModel> cartBox;
  CartRepo({required this.cartBox});

  OrderItemModel? searchItem(String cartKey) => cartBox.get(cartKey);

  Future<OrderItemModel> addtoCart(OrderItemModel item) async {
    final existing = searchItem(item.cartKey);
    if (existing != null) {
      existing.quantity++;
      await cartBox.put(existing.cartKey, existing);
      return existing;
    }
    await cartBox.put(item.cartKey, item);
    return item;
  }

  Future<void> deleteFromCart(String cartKey) => cartBox.delete(cartKey);
  Future<void> clearCart() => cartBox.clear();
  List<OrderItemModel> getAllItems() => cartBox.values.toList();

  Future<void> updateItem(OrderItemModel item, int newQ) async {
    final existing = searchItem(item.cartKey);
    if (existing == null) return;
    existing.quantity = newQ;
    await cartBox.put(existing.cartKey, existing);
  }
}
