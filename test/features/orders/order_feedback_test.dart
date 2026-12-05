import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:goodfood_ecosystem/core/localization/goodfood_localizations.dart';
import 'package:goodfood_ecosystem/features/chef/data/repositories/chef_orders_repository.dart';
import 'package:goodfood_ecosystem/features/chef/data/repositories/chef_orders_source.dart';
import 'package:goodfood_ecosystem/features/chef/data/services/chef_identity_service.dart';
import 'package:goodfood_ecosystem/features/chef/presentation/view/chef_view.dart';
import 'package:goodfood_ecosystem/features/customer_order_management/data/models/order_model.dart';
import 'package:goodfood_ecosystem/features/ratings/presentation/view/customer_feedback_screen.dart';

import '../chef/chef_orders_dashboard_test.dart' show ChefFixtureSource, order;
import '../chef/chef_orders_repository_test.dart' show TestAuth;

void main() {
  for (final language in ['en', 'ar']) {
    testWidgets(
      'whole-order feedback persists and is visible to assigned chef ($language)',
      (tester) async {
        tester.view.physicalSize = const Size(320, 900);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final store = FakeFirebaseFirestore();
        final customer = TestAuth('customer');
        final chef = TestAuth('assigned-chef');
        final other = TestAuth('other-chef');
        addTearDown(customer.changes.close);
        addTearDown(chef.changes.close);
        addTearDown(other.changes.close);
        for (final uid in ['assigned-chef', 'other-chef']) {
          await store.collection('users').doc(uid).set({
            'role': 'Chef',
            'status': 'Active',
            'name': uid,
          });
        }
        const id = 'delivered-document';
        final rating = store.collection('ratings').doc(id);
        await store.collection('orders').doc(id).set({
          'status': 'delivered',
          'customerId': 'customer',
          'acceptedByChefId': 'assigned-chef',
          'disp_id': 'GF-ABC',
          'meals': [
            {'meal_id': 'first', 'meal_name': 'Meal One'},
            {'meal_id': 'second', 'meal_name': 'Meal Two'},
          ],
        });

        final app = MaterialApp(
          locale: Locale(language),
          theme: language == 'ar' ? ThemeData.light() : ThemeData.dark(),
          supportedLocales: GoodFoodLocalizations.supportedLocales,
          localizationsDelegates: const [
            GoodFoodLocalizations.delegate,
            ...GlobalMaterialLocalizations.delegates,
          ],
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => Navigator.push<bool>(
                  context,
                  MaterialPageRoute(
                    builder: (_) => CustomerFeedbackScreen(
                      orderId: id,
                      store: store,
                      auth: customer,
                    ),
                  ),
                ),
                child: const Text('Open feedback'),
              ),
            ),
          ),
        );
        await tester.pumpWidget(app);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Open feedback'));
        await tester.pumpAndSettle();
        final groups = find.byWidgetPredicate(
          (widget) =>
              widget is Row &&
              widget.children.length == 5 &&
              widget.children.every((child) => child is IconButton),
        );
        for (final (index, value) in [(0, 4), (1, 5), (2, 3)]) {
          final star = find
              .descendant(
                of: groups.at(index),
                matching: find.byType(IconButton),
              )
              .at(value - 1);
          await tester.ensureVisible(star);
          await tester.tap(star);
          await tester.pump();
        }
        final field = find.byType(TextField);
        expect(field, findsOneWidget);
        await tester.ensureVisible(field);
        expect(
          find.text(
            language == 'ar'
                ? 'اكتب رأيك في الطلب'
                : 'Tell us about your order',
          ),
          findsOneWidget,
        );
        expect(
          tester.widget<TextField>(field).decoration!.hintText,
          language == 'ar'
              ? 'إيه رأيك في الأكل والخدمة؟'
              : 'How was your food and service?',
        );
        await tester.enterText(field, List.filled(501, 'x').join());
        expect(tester.widget<TextField>(field).controller!.text.length, 500);
        final notes = language == 'ar'
            ? '  \n  '
            : '  Fresh food\nFast service  ';
        await tester.enterText(field, notes);
        FocusManager.instance.primaryFocus?.unfocus();
        await tester.pumpAndSettle();
        final submit = find.text('Submit');
        await tester.ensureVisible(submit);
        await tester.tap(submit);
        await tester.pumpAndSettle();
        expect(find.text('Open feedback'), findsOneWidget);
        final saved = (await rating.get()).data()!;
        expect(saved['orderId'], id);
        expect(saved['overallRating'], 4);
        expect(saved['notes'], notes.trim());
        expect(saved['mealRatings'], hasLength(2));
        expect((await store.collection('ratings').get()).docs.single.id, id);
        await tester.runAsync(() async {
          final read = await ChefOrdersRepository(
            store: store,
            auth: chef,
          ).watchOrderFeedback(id).first.timeout(const Duration(seconds: 5));
          expect(read, (rating: 4, notes: notes.trim()));
          await expectLater(
            ChefOrdersRepository(
              store: store,
              auth: other,
            ).watchOrderFeedback(id).first.timeout(const Duration(seconds: 5)),
            throwsA(isA<ChefAccessDenied>()),
          );
        });
        await tester.tap(find.text('Open feedback'));
        await tester.pumpAndSettle();
        expect(
          find.text('You have already submitted feedback for this order.'),
          findsOneWidget,
        );
        expect(find.byType(TextField), findsNothing);
        expect((await rating.get()).data(), saved);

        final source = ChefFixtureSource()
          ..feedback = ChefOrdersRepository(
            store: store,
            auth: chef,
          ).watchOrderFeedback;
        addTearDown(source.changes.close);
        final delivered = order(id, OrderStatus.delivered);
        source.current = ChefOrderQueues(
          chef: const ChefIdentity(uid: 'assigned-chef', name: 'Assigned Chef'),
          incoming: [],
          active: [],
          ready: [],
          history: [
            OrderModel.fromMap({
              ...delivered.toMap(),
              'acceptedByChefId': 'assigned-chef',
            }, delivered.meals)..docId = id,
          ],
        );
        await tester.pumpWidget(
          MaterialApp(
            key: const ValueKey('chef'),
            home: ChefView(source: source),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byTooltip('Order History'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('#delivered-document'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));
        expect(find.text('4.0/5'), findsOneWidget);
        if (notes.trim().isNotEmpty) {
          expect(find.text(notes.trim()), findsOneWidget);
        } else {
          expect(find.text('Not rated yet'), findsNothing);
        }
        expect(tester.takeException(), isNull);
      },
    );
  }
}
