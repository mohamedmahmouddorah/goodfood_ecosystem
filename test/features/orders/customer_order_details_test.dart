import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:goodfood_ecosystem/core/localization/goodfood_localizations.dart';
import 'package:goodfood_ecosystem/features/customer_order_management/data/models/order_item_model.dart';
import 'package:goodfood_ecosystem/features/customer_order_management/data/models/order_model.dart';
import 'package:goodfood_ecosystem/features/menu/presentation/widgets/meal_image.dart';
import 'package:goodfood_ecosystem/features/orders/presentation/view/customer_orders_screen.dart';
import 'package:goodfood_ecosystem/features/ratings/presentation/view/customer_feedback_screen.dart';
import 'package:goodfood_ecosystem/main.dart';

import 'customer_orders_test.dart' as fixtures;

void main() {
  testWidgets(
    'Arabic rating button opens the existing screen with document ID',
    (tester) async {
      final order = fixtures.order('GF-RATE', OrderStatus.delivered, 1)
        ..docId = 'rating-document-id';
      final navigator = GlobalKey<NavigatorState>();
      await tester.pumpWidget(
        MaterialApp(
          navigatorKey: navigator,
          locale: const Locale('ar'),
          supportedLocales: GoodFoodLocalizations.supportedLocales,
          localizationsDelegates: const [
            GoodFoodLocalizations.delegate,
            ...GlobalMaterialLocalizations.delegates,
          ],
          home: CustomerOrdersScreen(
            loadOrders: () => Stream.value([order]),
            onRateMeal: (id, _) =>
                openCustomerOrderRating(navigator.currentContext!, id),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('سجل الطلبات'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('#GF-RATE'));
      await tester.pumpAndSettle();
      final rating = find.widgetWithText(FilledButton, 'تقييم');
      await tester.ensureVisible(rating);
      await tester.tap(rating);
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<CustomerFeedbackScreen>(find.byType(CustomerFeedbackScreen))
            .orderId,
        'rating-document-id',
      );
    },
  );

  testWidgets('only the Ready order owner can attempt confirmation', (
    tester,
  ) async {
    final customers = StreamController<String?>.broadcast();
    final orders = StreamController<List<OrderModel>>();
    addTearDown(customers.close);
    addTearDown(orders.close);
    final order = fixtures.order('GF-READY', OrderStatus.ready, 1);
    final owned = OrderModel.fromMap({
      ...order.toMap(),
      'customerId': 'owner',
    }, order.meals)..docId = 'ready-document';
    final attempted = <String>[];
    await tester.pumpWidget(
      MaterialApp(
        home: CustomerOrdersScreen(
          loadOrders: () => orders.stream,
          watchCustomerId: () => customers.stream,
          confirmDelivery: (id) async {
            attempted.add(id);
            if (attempted.length == 1) {
              throw FirebaseException(
                plugin: 'cloud_firestore',
                code: 'permission-denied',
              );
            }
            orders.add([
              OrderModel.fromMap({
                ...owned.toMap(),
                'status': OrderStatus.delivered.name,
              }, owned.meals)..docId = id,
            ]);
          },
        ),
      ),
    );
    orders.add([owned]);
    await tester.pumpAndSettle();
    await tester.tap(find.text('#GF-READY'));
    await tester.pumpAndSettle();
    final button = find.widgetWithText(FilledButton, "I've Received My Order");
    customers.add('other');
    await tester.pumpAndSettle();
    expect(button, findsNothing);
    customers.add('owner');
    await tester.pumpAndSettle();
    expect(button, findsOneWidget);
    await tester.tap(button);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(attempted, isEmpty);
    await tester.tap(find.widgetWithText(FilledButton, 'Confirm Delivery'));
    await tester.pumpAndSettle();
    expect(attempted, ['ready-document']);
    expect(
      find.text('You do not have permission to confirm delivery.'),
      findsOneWidget,
    );
    expect(find.text('Ready'), findsOneWidget);

    await tester.tap(button);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.widgetWithText(FilledButton, 'Confirm Delivery'));
    await tester.pumpAndSettle();
    expect(button, findsNothing);
    expect(find.text('Delivered'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('#GF-READY'), findsNothing);
    await tester.tap(find.text('Order History'));
    await tester.pumpAndSettle();
    expect(find.text('#GF-READY'), findsOneWidget);
  });

  testWidgets('rating is offered once for the delivered order', (tester) async {
    final orders = StreamController<List<OrderModel>>();
    addTearDown(orders.close);
    final ratings = <List<String>>[];
    final original = fixtures.order('GF-FIRST', OrderStatus.pending, 2);
    final other = fixtures.order('GF-SECOND', OrderStatus.pending, 1);
    final firstMeal = original.meals.single;
    final secondMeal = OrderItemModel(
      mealId: 'second-meal-id',
      mealName: 'Second saved meal',
      mealImage: '',
      quantity: 2,
      unitPrice: 4,
    );
    final meals = [firstMeal, secondMeal, firstMeal];
    OrderModel update(OrderStatus status) => OrderModel.fromMap({
      ...original.toMap(),
      'status': status.name,
      'disp_id': 'GF-FIRST',
    }, meals)..docId = 'first-document-id';

    await tester.pumpWidget(
      MaterialApp(
        home: CustomerOrdersScreen(
          loadOrders: () => orders.stream,
          onRateMeal: (orderId, mealId) => ratings.add([orderId, mealId]),
        ),
      ),
    );
    orders.add([update(OrderStatus.pending), other]);
    await tester.pumpAndSettle();

    await tester.tap(find.text('#GF-SECOND'));
    await tester.pumpAndSettle();
    expect(find.text('Order Details'), findsOneWidget);
    expect(find.text('Second saved meal'), findsNothing);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Your orders'), findsOneWidget);

    await tester.tap(find.text('#GF-FIRST'));
    await tester.pumpAndSettle();
    expect(find.text('Order Items'), findsOneWidget);
    expect(find.text('Table 5'), findsOneWidget);
    expect(find.text('Second saved meal'), findsOneWidget);
    expect(find.text('Qty: 2'), findsOneWidget);
    expect(find.text('Qty: 3'), findsNWidgets(2));
    final rate = find.widgetWithText(FilledButton, 'Rate this order');
    expect(rate, findsNothing);

    orders.add([update(OrderStatus.preparing), other]);
    await tester.pumpAndSettle();
    expect(find.text('Preparing'), findsOneWidget);
    expect(rate, findsNothing);

    orders.add([update(OrderStatus.ready), other]);
    await tester.pumpAndSettle();
    expect(rate, findsNothing);

    orders.add([update(OrderStatus.delivered), other]);
    await tester.pumpAndSettle();
    expect(rate, findsOneWidget);
    await tester.ensureVisible(rate);
    await tester.tap(rate);
    expect(ratings, [
      ['first-document-id', ''],
    ]);

    orders.add([update(OrderStatus.canceled), other]);
    await tester.pumpAndSettle();
    expect(find.text('Cancelled'), findsOneWidget);
    expect(rate, findsNothing);
    orders.add([other]);
    await tester.pumpAndSettle();
    expect(find.text('This order is unavailable.'), findsOneWidget);
  });

  testWidgets(
    'delivered order without a rating callback fits a narrow screen',
    (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final original = fixtures.order('GF-READY', OrderStatus.delivered, 1);
      const imageUrl = 'https://example.test/saved-order-image.jpg';
      final meal = OrderItemModel(
        mealId: 'meal-id',
        mealName: 'A long meal name that needs to wrap across multiple lines',
        mealImage: imageUrl,
        quantity: 3,
        unitPrice: 10,
      );
      final order = OrderModel.fromMap(original.toMap(), [meal])
        ..docId = original.docId;
      await tester.pumpWidget(
        MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: const TextScaler.linear(1.5)),
            child: child!,
          ),
          home: CustomerOrdersScreen(loadOrders: () => Stream.value([order])),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Order History'));
      await tester.pumpAndSettle();
      final readyCard = find.text('#GF-READY');
      await tester.ensureVisible(readyCard);
      await tester.pumpAndSettle();
      await tester.tap(readyCard);
      await tester.pumpAndSettle();
      expect(find.text('Order Details'), findsOneWidget);

      expect(find.text(meal.mealName), findsOneWidget);
      expect(find.text('Qty: 3'), findsOneWidget);
      final image = tester.widget<MealImage>(find.byType(MealImage));
      expect(image.url, imageUrl);
      final rate = find.widgetWithText(FilledButton, 'Rate this order');
      expect(rate, findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
}
