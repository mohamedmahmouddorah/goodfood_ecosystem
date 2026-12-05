import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:goodfood_ecosystem/features/chef/data/repositories/chef_orders_repository.dart';
import 'package:goodfood_ecosystem/features/chef/data/repositories/chef_orders_source.dart';
import 'package:goodfood_ecosystem/features/chef/data/services/chef_identity_service.dart';
import 'package:goodfood_ecosystem/features/customer_order_management/data/models/order_model.dart';
import 'package:goodfood_ecosystem/features/orders/data/repositories/customer_orders_repository.dart';

class TestUser implements User {
  TestUser(this.uid);
  @override
  final String uid;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class TestAuth implements FirebaseAuth {
  TestAuth(String uid) : currentUser = TestUser(uid);
  @override
  User? currentUser;
  final changes = StreamController<User?>.broadcast();
  void signOutLocally() {
    currentUser = null;
    changes.add(null);
  }

  @override
  Stream<User?> authStateChanges() => Stream.multi((controller) {
    controller.add(currentUser);
    final subscription = changes.stream.listen(controller.add);
    controller.onCancel = subscription.cancel;
  });
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Map<String, dynamic> legacyOrder() => {
  'disp_id': 'GF-TEST',
  'table_no': 5,
  'no_of_guests': 2,
  'meals': [
    {
      'meal_id': 'test',
      'meal_name': 'Test meal',
      'meal_image': '',
      'quantity': 2,
      'unit_price': 10,
    },
  ],
  'status': 'pending',
  'subtotal': 20,
  'service_charge': 0,
  'total': 20,
  'created_at': Timestamp.fromDate(DateTime.utc(2026, 11, 17, 12)),
};

Future<ChefOrderQueues> waitQueue(
  ChefOrdersRepository repo,
  bool Function(ChefOrderQueues) predicate,
) => repo.watch().firstWhere(predicate).timeout(const Duration(seconds: 5));

void main() {
  test(
    'customer delivery updates the customer and assigned chef streams',
    () async {
      final store = FakeFirebaseFirestore();
      final chefAuth = TestAuth('chef'), customerAuth = TestAuth('customer');
      addTearDown(chefAuth.changes.close);
      addTearDown(customerAuth.changes.close);
      await store.collection('users').doc('chef').set({
        'name': 'Chef',
        'role': 'Chef',
        'status': 'Active',
      });
      final ref = store.collection('orders').doc('order');
      await ref.set({...legacyOrder(), 'customerId': 'customer'});
      final chef = ChefOrdersRepository(store: store, auth: chefAuth);
      final customer = CustomerOrdersRepository(store);
      await expectLater(
        customer.confirmDelivery('order', customerAuth),
        throwsStateError,
      );
      await chef.accept('order');
      await chef.markReady('order');
      await expectLater(
        customer.confirmDelivery('order', chefAuth),
        throwsStateError,
      );
      final customerUpdate = customer
          .watchOrders(['order'])
          .firstWhere(
            (orders) => orders.single.status == OrderStatus.delivered,
          );
      final chefUpdate = waitQueue(
        chef,
        (queue) =>
            queue.history.any((order) => order.status == OrderStatus.delivered),
      );
      await customer.confirmDelivery('order', customerAuth);
      expect((await customerUpdate).single.docId, 'order');
      final queues = await chefUpdate;
      expect(queues.ready, isEmpty);
      expect(queues.history.single.status, OrderStatus.delivered);
      final deliveredAt = (await ref.get()).data()!['deliveredAt'];
      expect(deliveredAt, isA<Timestamp>());
      await customer.confirmDelivery('order', customerAuth);
      expect((await ref.get()).data()!['deliveredAt'], deliveredAt);
    },
  );

  test(
    'legacy missing and explicit null fields preserve original serialization',
    () {
      for (final fields in [
        <String, dynamic>{},
        {
          'acceptedByChefId': null,
          'acceptedByChefName': null,
          'acceptedAt': null,
          'readyAt': null,
        },
      ]) {
        final model = OrderModel.fromMap({...legacyOrder(), ...fields}, []);
        expect(model.isUnassigned, isTrue);
        expect(model.acceptedAt, isNull);
        expect(model.readyAt, isNull);
        expect(model.toMap().containsKey('acceptedByChefId'), isFalse);
        expect(model.toMap()['status'], 'pending');
      }
    },
  );

  test(
    'optional assignment metadata round-trips without changing the enum',
    () {
      final accepted = Timestamp.fromDate(DateTime.utc(2026, 11, 17, 12, 1));
      final ready = Timestamp.fromDate(DateTime.utc(2026, 11, 17, 12, 15));
      final data = {
        ...legacyOrder(),
        'status': 'ready',
        'acceptedByChefId': 'a',
        'acceptedByChefName': 'Original Chef',
        'acceptedAt': accepted,
        'readyAt': ready,
      };
      final model = OrderModel.fromMap(data, []);
      expect(model.acceptedByChefId, 'a');
      expect(model.acceptedByChefName, 'Original Chef');
      expect(model.toMap()['acceptedAt'], accepted);
      expect(model.toMap()['readyAt'], ready);
      expect(model.status, OrderStatus.ready);
      expect(model.isUnassigned, isFalse);
      expect(OrderStatus.values.map((value) => value.name), [
        'pending',
        'preparing',
        'ready',
        'delivered',
        'canceled',
      ]);
    },
  );

  test(
    'real repository assigns an Auth UID, switches queues, and customer parsing receives Ready',
    () async {
      final store = FakeFirebaseFirestore();
      final authA = TestAuth('auth-a'), authB = TestAuth('auth-b');
      addTearDown(authA.changes.close);
      addTearDown(authB.changes.close);
      await store.collection('users').doc('auth-a').set({
        'uid': 'forged-profile-id',
        'name': 'Original Chef',
        'role': 'Chef',
        'status': 'Active',
      });
      await store.collection('users').doc('auth-b').set({
        'name': 'Chef B',
        'role': 'Chef',
        'status': 'Active',
      });
      await store.collection('orders').doc('order').set(legacyOrder());
      final a = ChefOrdersRepository(store: store, auth: authA);
      final b = ChefOrdersRepository(store: store, auth: authB);
      expect(
        (await waitQueue(
          a,
          (queue) => queue.incoming.isNotEmpty,
        )).incoming.single.docId,
        'order',
      );
      expect(
        (await waitQueue(
          b,
          (queue) => queue.incoming.isNotEmpty,
        )).incoming.single.docId,
        'order',
      );
      await a.accept('order');
      final assigned = (await store.collection('orders').doc('order').get())
          .data()!;
      expect(assigned['acceptedByChefId'], 'auth-a');
      expect(assigned['acceptedByChefName'], 'Original Chef');
      expect(assigned['acceptedAt'], isA<Timestamp>());
      expect(
        (await waitQueue(
          a,
          (queue) => queue.active.isNotEmpty,
        )).active.single.status,
        OrderStatus.preparing,
      );
      final other = await waitQueue(b, (queue) => queue.incoming.isEmpty);
      expect(other.active, isEmpty);
      expect(other.ready, isEmpty);
      await expectLater(b.accept('order'), throwsA(isA<ChefOrderConflict>()));
      await expectLater(b.markReady('order'), throwsA(isA<ChefAccessDenied>()));

      final customerUpdates = CustomerOrdersRepository(
        store,
      ).watchOrders(['order']);
      final receivedReady = customerUpdates.firstWhere(
        (orders) => orders.single.status == OrderStatus.ready,
      );
      await store.collection('users').doc('auth-a').update({
        'name': 'Renamed Chef',
      });
      await a.markReady('order');
      final customerOrder = (await receivedReady).single;
      expect(customerOrder.acceptedByChefName, 'Original Chef');
      expect(customerOrder.readyAt, isNotNull);
      final reopened = ChefOrdersRepository(store: store, auth: authA);
      final restored = await waitQueue(
        reopened,
        (queue) => queue.ready.isNotEmpty,
      );
      expect(restored.ready.single.acceptedByChefId, 'auth-a');
      expect(restored.active, isEmpty);
      expect(restored.history.single.docId, 'order');
    },
  );

  test(
    'history includes only assigned ready, delivered and canceled orders',
    () async {
      final store = FakeFirebaseFirestore();
      final authA = TestAuth('a');
      final authB = TestAuth('b');
      addTearDown(authA.changes.close);
      addTearDown(authB.changes.close);
      for (final uid in ['a', 'b']) {
        await store.collection('users').doc(uid).set({
          'name': uid,
          'role': 'Chef',
          'status': 'Active',
        });
        for (final status in OrderStatus.values) {
          await store.collection('orders').doc('$uid-${status.name}').set({
            ...legacyOrder(),
            'status': status.name,
            'acceptedByChefId': uid,
          });
        }
      }
      await store.collection('orders').doc('unassigned').set({
        ...legacyOrder(),
        'status': 'canceled',
      });
      final repo = ChefOrdersRepository(store: store, auth: authA);
      final historyA = (await waitQueue(repo, (_) => true)).history;
      final historyB = (await waitQueue(
        ChefOrdersRepository(store: store, auth: authB),
        (_) => true,
      )).history;
      expect(
        historyA.map((order) => order.docId),
        unorderedEquals(['a-ready', 'a-delivered', 'a-canceled']),
      );
      expect(
        historyB.map((order) => order.docId),
        unorderedEquals(['b-ready', 'b-delivered', 'b-canceled']),
      );

      final initial = Completer<void>();
      final cleared = Completer<void>();
      final switched = Completer<ChefOrderQueues>();
      final subscription = repo.watch().listen(
        (queues) {
          if (queues.chef.uid == 'a' && !initial.isCompleted) {
            initial.complete();
          }
          if (queues.chef.uid == 'b' && !switched.isCompleted) {
            expect(cleared.isCompleted, isTrue);
            switched.complete(queues);
          }
        },
        onError: (Object error) {
          if (error is ChefAccessDenied && !cleared.isCompleted) {
            cleared.complete();
          }
        },
      );
      addTearDown(subscription.cancel);
      await initial.future.timeout(const Duration(seconds: 5));
      authA.currentUser = TestUser('b');
      authA.changes.add(authA.currentUser);
      await cleared.future.timeout(
        const Duration(seconds: 5),
        onTimeout: () => fail('Previous chef queues were not cleared.'),
      );
      expect(
        (await switched.future.timeout(
          const Duration(seconds: 5),
          onTimeout: () => fail('New chef queues did not load.'),
        )).history.map((order) => order.docId),
        unorderedEquals(['b-ready', 'b-delivered', 'b-canceled']),
      );
    },
  );

  test(
    'inactive users and partially assigned pending orders cannot be claimed',
    () async {
      final store = FakeFirebaseFirestore();
      final auth = TestAuth('a');
      addTearDown(auth.changes.close);
      final repo = ChefOrdersRepository(store: store, auth: auth);
      await store.collection('users').doc('a').set({
        'name': 'A',
        'role': 'Chef',
        'status': 'Inactive',
      });
      await store.collection('orders').doc('order').set(legacyOrder());
      await expectLater(repo.accept('order'), throwsA(isA<ChefAccessDenied>()));
      await store.collection('users').doc('a').update({'status': 'Active'});
      await store.collection('orders').doc('order').update({
        'acceptedByChefName': 'Partial assignment',
      });
      expect(
        (await waitQueue(repo, (queue) => queue.incoming.isEmpty)).incoming,
        isEmpty,
      );
      await expectLater(
        repo.accept('order'),
        throwsA(isA<ChefOrderConflict>()),
      );
    },
  );

  test(
    'sign-out cancels the old identity listeners before further data can appear',
    () async {
      final store = FakeFirebaseFirestore();
      final auth = TestAuth('a');
      addTearDown(auth.changes.close);
      await store.collection('users').doc('a').set({
        'name': 'A',
        'role': 'Chef',
        'status': 'Active',
      });
      final repo = ChefOrdersRepository(store: store, auth: auth);
      final loaded = Completer<void>(), denied = Completer<void>();
      var eventCount = 0;
      final subscription = repo.watch().listen(
        (_) {
          eventCount++;
          if (!loaded.isCompleted) loaded.complete();
        },
        onError: (Object error) {
          if (error is ChefAccessDenied && !denied.isCompleted) {
            denied.complete();
          }
        },
      );
      addTearDown(subscription.cancel);
      await loaded.future.timeout(const Duration(seconds: 5));
      auth.signOutLocally();
      await denied.future.timeout(const Duration(seconds: 5));
      final before = eventCount;
      await store.collection('orders').doc('new').set(legacyOrder());
      await Future<void>.delayed(const Duration(milliseconds: 30));
      expect(eventCount, before);
      await expectLater(repo.accept('new'), throwsA(isA<ChefAccessDenied>()));
    },
  );
}
