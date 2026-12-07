import 'dart:async';

import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:goodfood_ecosystem/features/chef_bot/chef_order_assistant.dart';
import 'package:goodfood_ecosystem/features/chef_bot/chef_order_scope.dart';
import 'package:goodfood_ecosystem/features/customer_order_management/data/models/order_model.dart';

OrderModel _order(
  String id, {
  String? owner = 'customer-a',
  String? session = 'table-a',
  int timestamp = 200,
  OrderStatus status = OrderStatus.pending,
}) => OrderModel(
  docId: id,
  dispId: id,
  tableNo: 1,
  noOfGuests: 1,
  meals: [],
  status: status,
  subtotal: 160,
  serviceCharge: 16,
  total: 176,
  createdAt: DateTime.fromMillisecondsSinceEpoch(timestamp),
  customerId: owner,
  sessionId: session,
);

void main() {
  test(
    'routes Egyptian and English order questions while preserving food requests',
    () {
      const examples = {
        'الأوردر بتاعي وصل لفين؟': ChefOrderIntent.status,
        'طلبي جاهز ولا لسه؟': ChefOrderIntent.status,
        'الشيف بدأ يحضر الأكل؟': ChefOrderIntent.status,
        'أنا طلبت إيه؟': ChefOrderIntent.details,
        'إجمالي الأوردر كام؟': ChefOrderIntent.total,
        'آخر أوردر عملته كان إيه؟': ChefOrderIntent.latest,
        'وريني طلباتي.': ChefOrderIntent.history,
        'أنا كنت كاتب ملاحظات إيه؟': ChefOrderIntent.notes,
        'عايز أشوف تفاصيل الأوردر.': ChefOrderIntent.details,
        'هو الطلب اتسلم؟': ChefOrderIntent.status,
        'الأوردر هيوصل بعد قد إيه؟': ChefOrderIntent.eta,
        'Where is my order?': ChefOrderIntent.status,
        'Is my food ready?': ChefOrderIntent.status,
        'Has the chef started preparing my meal?': ChefOrderIntent.status,
        'What did I order?': ChefOrderIntent.details,
        'How much was my order?': ChefOrderIntent.total,
        'Show my latest order.': ChefOrderIntent.latest,
        'Show my orders.': ChefOrderIntent.history,
        'What notes did I leave?': ChefOrderIntent.notes,
        'Open my order details.': ChefOrderIntent.details,
        'Has my order been delivered?': ChefOrderIntent.status,
        'When will my order arrive?': ChefOrderIntent.eta,
        'Cancel my order.': ChefOrderIntent.readOnly,
        'افتح السلة': ChefOrderIntent.cart,
      };
      for (final entry in examples.entries) {
        expect(
          ChefOrderQuery.parse(entry.key)?.intent,
          entry.value,
          reason: entry.key,
        );
      }
      for (final food in [
        'معايا 200 جنيه وعايز برجر',
        'عايز حاجة حارة',
        'How much is a burger?',
        'I want to order 2 burgers',
      ]) {
        expect(
          ChefOrderQuery.parse(food, selectedId: '101'),
          isNull,
          reason: food,
        );
      }
      final followUp = ChefOrderQuery.parse('طب كان بكام؟', selectedId: '102');
      expect(followUp?.intent, ChefOrderIntent.total);
      expect(followUp?.selectedId, '102');
    },
  );

  test(
    'uses only supplied IDs, asks to choose and handles uncertain timestamps',
    () {
      final first = _order('105');
      final second = _order('103', timestamp: 100);
      const status = ChefOrderQuery(ChefOrderIntent.status);
      const latest = ChefOrderQuery(ChefOrderIntent.latest);
      expect(ChefOrderResult.resolve(status, []).orders, isEmpty);
      expect(ChefOrderResult.resolve(status, [first, second]).choose, isTrue);
      expect(ChefOrderResult.resolve(latest, [first, second]).orders, [first]);
      expect(
        ChefOrderResult.resolve(latest, [first, _order('106')]).choose,
        isTrue,
      );
      expect(
        ChefOrderResult.resolve(latest, [
          first,
          _order('107', timestamp: 0),
        ]).choose,
        isTrue,
      );
      expect(
        ChefOrderResult.resolve(ChefOrderQuery.parse('Order #103')!, [
          first,
          second,
        ]).orders,
        [second],
      );
      expect(
        ChefOrderResult.resolve(ChefOrderQuery.parse('Order #999')!, [
          first,
          second,
        ]).orders,
        isEmpty,
      );
      expect(
        ChefOrderResult.resolve(const ChefOrderQuery(ChefOrderIntent.history), [
          first,
          second,
          _order('102'),
          _order('101'),
        ]).orders.length,
        3,
      );
    },
  );

  test(
    'uses real enum statuses, omits ETA guesses, and rejects unknown stored status',
    () async {
      const messages = [
        'Your order is in and is still waiting to be prepared.',
        'The kitchen is working on your order.',
        'Good news! Your order is marked ready.',
        'Enjoy! Your order is marked delivered.',
        'Your order is marked cancelled.',
      ];
      for (final status in OrderStatus.values) {
        final order = _order('105', status: status);
        expect(
          ChefOrderResult.resolve(
            const ChefOrderQuery(ChefOrderIntent.status),
            [order],
          ).message,
          messages[status.index],
        );
      }
      final eta = ChefOrderResult.resolve(
        const ChefOrderQuery(ChefOrderIntent.eta),
        [_order('105')],
      );
      expect(eta.message, startsWith('I don’t have a confirmed'));
      expect(RegExp(r'\d').hasMatch(eta.message), isFalse);
      final document = FakeFirebaseFirestore()
          .collection('orders')
          .doc('unknown');
      await document.set({
        ..._order('unknown').toMap(),
        'status': 'unknown_state',
      });
      expect(OrderModel.tryFromDocument(await document.get()), isNull);
    },
  );

  test(
    'owned stream drops foreign orders and cannot switch to another account',
    () async {
      final records = StreamController<List<OrderModel>>();
      final ids = StreamController<Object?>();
      final session = ValueNotifier(false);
      addTearDown(records.close);
      addTearDown(ids.close);
      addTearDown(session.dispose);
      var current = true;
      final scope = ChefOrderScope(
        customerId: 'customer-a',
        sessionId: null,
        owned: true,
        guest: false,
        isCurrent: () => current,
        loadOrders: () => records.stream,
        watchIdentity: () => ids.stream,
        sessionChanges: session,
      );
      final owned = _order('105');
      final future = scope.watch().toList();
      records.add([
        owned,
        _order('foreign', owner: 'customer-b'),
        _order('missing-owner', owner: null),
      ]);
      await Future<void>.delayed(Duration.zero);
      current = false;
      ids.add('customer-b');
      expect(await future, [
        [owned],
        <OrderModel>[],
      ]);
      current = true;
      expect(await scope.watch().single, isEmpty);
    },
  );

  test(
    'guest session gating clears revoked results and never reads without identity',
    () async {
      final session = ValueNotifier(true);
      final records = StreamController<List<OrderModel>>();
      addTearDown(session.dispose);
      addTearDown(records.close);
      var loads = 0;
      ChefOrderScope scope({String? uid, required bool useOwned}) =>
          ChefOrderScope(
            customerId: uid,
            sessionId: 'table-a',
            owned: useOwned,
            guest: true,
            isCurrent: () => session.value,
            loadOrders: () {
              loads++;
              return records.stream;
            },
            watchIdentity: () => const Stream.empty(),
            sessionChanges: session,
          );
      expect(await scope(useOwned: true).watch().single, isEmpty);
      expect(loads, 0);
      final saved = _order('guest-order', owner: null);
      final tracked = scope(useOwned: false);
      final result = tracked.watch().toList();
      records.add([
        saved,
        _order('other-table', owner: null, session: 'table-b'),
        _order('other-owner'),
      ]);
      await Future<void>.delayed(Duration.zero);
      session.value = false;
      expect(await result, [
        [saved],
        <OrderModel>[],
      ]);
      expect(loads, 1);
    },
  );
}
