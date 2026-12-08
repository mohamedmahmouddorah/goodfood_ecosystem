import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:goodfood_ecosystem/core/localization/goodfood_localizations.dart';
import 'package:goodfood_ecosystem/features/customer_order_management/presentation/view/customer_details_view.dart';
import 'package:goodfood_ecosystem/features/customer_order_management/presentation/view_model/cart_cubit.dart';
import 'package:goodfood_ecosystem/features/customer_order_management/presentation/view_model/cart_state.dart';
import 'package:goodfood_ecosystem/features/customer_order_management/presentation/view_model/customer_order_cubit.dart';
import 'package:goodfood_ecosystem/features/menu/presentation/view_model/menu_cubit.dart';
import 'package:goodfood_ecosystem/features/menu/presentation/view_model/menu_state.dart';

void main() {
  testWidgets('customer details no longer asks for a table number', (
    tester,
  ) async {
    final customer = CustomerOrderCubit(
      store: FakeFirebaseFirestore(),
      secureCustomerFlow: false,
    );
    addTearDown(customer.close);

    await tester.pumpWidget(
      MaterialApp(
        supportedLocales: GoodFoodLocalizations.supportedLocales,
        localizationsDelegates: const [
          GoodFoodLocalizations.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
        home: MultiBlocProvider(
          providers: [
            BlocProvider.value(value: customer),
            BlocProvider<MenuCubit>.value(value: _UnusedMenuCubit()),
            BlocProvider<CartCubit>.value(value: _UnusedCartCubit()),
          ],
          child: const CustomerDetailsView(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Table Number'), findsNothing);
    expect(find.text('Enter table number'), findsNothing);
    expect(
      find.text('Please enter your details to start ordering.'),
      findsOneWidget,
    );
    expect(find.byType(TextFormField), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

class _UnusedMenuCubit extends Fake implements MenuCubit {
  @override
  Stream<MenuState> get stream => const Stream.empty();
}

class _UnusedCartCubit extends Fake implements CartCubit {
  @override
  Stream<CartState> get stream => const Stream.empty();
}
