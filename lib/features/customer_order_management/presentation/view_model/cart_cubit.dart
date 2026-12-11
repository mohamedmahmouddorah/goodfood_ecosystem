import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:goodfood_ecosystem/features/customer_order_management/data/models/order_item_model.dart';
import 'package:goodfood_ecosystem/features/customer_order_management/data/repositry/cart_repo.dart';
import 'package:goodfood_ecosystem/features/customer_order_management/presentation/view_model/cart_state.dart';
import 'package:goodfood_ecosystem/features/menu/data/models/meal_model.dart';
import 'package:goodfood_ecosystem/features/menu/data/repositories/menu_repository.dart';

class CartCubit extends Cubit<CartState> {
  CartCubit({required this.repo, required this.menuRepository})
      : super(CartIntialState()) {
    _menuSubscription = menuRepository.watchAvailableMeals()
        .map((snapshot) => snapshot.meals)
        .listen(
          _syncWithMeals,
          onError: (Object error, StackTrace stackTrace) {},
        );
    _localChangesSubscription = menuRepository.localChanges.listen((_) async {
      final cachedMeals = await menuRepository.readMealsFromCache();
      if (cachedMeals != null) await _syncWithMeals(cachedMeals);
    });
  }

  final CartRepo repo;
  final MenuRepository menuRepository;
  StreamSubscription<List<MealModel>>? _menuSubscription;
  StreamSubscription<void>? _localChangesSubscription;

  bool get hasUnavailableItems => cartItems.any((item) => !item.isAvailable);

  Future<bool> refreshCartFromMenu() async {
    try {
      final latestMeals = await menuRepository.readAvailableMealsFromServer()
          .timeout(const Duration(seconds: 10));
      await _syncWithMeals(latestMeals);
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> _syncWithMeals(List<MealModel> meals) async {
    if (isClosed) return;
    final mealsById = {for (final meal in meals) meal.id: meal};
    var changed = false;

    for (final item in cartItems) {
      final meal = mealsById[item.mealId];
      final available = meal != null && meal.isAvailable;
      var itemChanged = false;
      if (item.isAvailable != available) {
        item.isAvailable = available;
        itemChanged = true;
      }
      if (meal != null && meal.isAvailable) {
        final latestPrice = _calculateCurrentPrice(meal, item.selectedOptions);
        if (item.unitPrice != latestPrice) {
          item.unitPrice = latestPrice;
          itemChanged = true;
        }
      }
      if (itemChanged) {
        changed = true;
        await repo.updateItem(item, item.quantity);
      }
    }

    if (changed && !isClosed) {
      emit(CartLoadDataSuccessState(cartItems: List.unmodifiable(cartItems)));
    }
  }

  double _calculateCurrentPrice(
    MealModel meal,
    Map<String, String> selectedOptions,
  ) {
    var price = meal.price;
    for (final entry in selectedOptions.entries) {
      if (entry.key.toLowerCase() == 'notes') continue;
      MealOptionGroup? group;
      for (final candidate in meal.customizationGroups) {
        if (candidate.name == entry.key) {
          group = candidate;
          break;
        }
      }
      if (group == null) continue;
      final selectedNames = entry.value
          .split('|')
          .where((value) => value.isNotEmpty)
          .toSet();
      for (final option in group.options) {
        if (selectedNames.contains(option.name)) {
          price += option.priceAdjustment;
        }
      }
    }
    return price;
  }
  List<OrderItemModel> cartItems = [];
  Future<void> addToCart(MealModel meal, {Map<String, String> selectedOptions = const {}, double? selectedPrice}) async {
    emit(AddToCartLoadingState(cartItems: cartItems));
    try {
      final OrderItemModel item = await repo.addtoCart(
        OrderItemModel(
          mealId: meal.id,
          mealName: meal.name,
          mealImage: meal.imageUrl,
          quantity: 1,
          unitPrice: selectedPrice ?? meal.price,
          selectedOptions: selectedOptions,
        ),
      );
      int ind = cartItems.indexWhere((e) => e.cartKey == item.cartKey);
      if (ind == -1) { cartItems.add(item); } else { cartItems[ind] = item; }
      emit(AddToCartSuccessState(item: item , cartItems:cartItems ));
    } catch (e) {
      emit(
        AddToCartFailState(
          msg: "An error occured while adding to cart, plase try again",
          cartItems: cartItems
        ),
      );
    }
  }
  Future<void> removeFromCart (OrderItemModel item)async {
    try{
       await repo.deleteFromCart(item.cartKey);
       int ind = cartItems.indexWhere((e) => e.cartKey == item.cartKey);
       if(ind != -1){
       cartItems.removeAt(ind);
       }
       emit(RemoveFromCartSccessState(cartItems: cartItems , removedItem: item));
    }catch(e){
      emit(RemoveFromCartFailState(msg: e.toString() , cartItems: cartItems));
    }
  }
  void loadCartData (){
    emit(CartLoadDataLoadingState());
    try{
      cartItems = repo.getAllItems();
      emit(CartLoadDataSuccessState(cartItems: cartItems));
    } catch(e){
      emit(CartLoadDataFailState(msg: e.toString() , cartItems: cartItems));
    }
  }
  void updateQuantity(OrderItemModel item, int newQuan) {
    item.quantity = newQuan;
    repo.updateItem(item, newQuan);
    emit(CartUpdateQuantitySuccessState(newQuan: newQuan , cartItems: cartItems));
  }

  Future<void> clearCart() async {
    await repo.clearCart();
    cartItems.clear();
    emit(CartLoadDataSuccessState(cartItems: cartItems));
  }
  @override
  Future<void> close() async {
    await _menuSubscription?.cancel();
    await _localChangesSubscription?.cancel();
    return super.close();
  }

  double get subTotal {
    double sub = 0;
    for(var i in cartItems){
      sub += i.unitPrice * i.quantity;
    }
    return sub;
  }
  double get tax  => subTotal*0.1;
  double get total => subTotal + tax;
}
