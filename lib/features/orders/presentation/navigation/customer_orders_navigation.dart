import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:goodfood_ecosystem/features/customer_order_management/presentation/view/customer_details_view.dart';
import 'package:goodfood_ecosystem/features/customer_order_management/presentation/view_model/customer_order_cubit.dart';

class CustomerOrdersRouteArguments {
  const CustomerOrdersRouteArguments({
    required this.orderIds,
    required this.onHomeTap,
  });

  final List<String> orderIds;
  final VoidCallback onHomeTap;
}

/// Opens order history while retaining the current customer flow for Home/edit.
Future<T?> openCustomerOrders<T>(
  BuildContext context, {
  String? confirmedOrderId,
  bool replaceCurrent = false,
}) {
  final customerCubit = context.read<CustomerOrderCubit>();
  final orderIds = <String>[
    if (confirmedOrderId != null && confirmedOrderId.isNotEmpty)
      confirmedOrderId,
  ];

  final routeArguments = CustomerOrdersRouteArguments(
      orderIds: orderIds,
      onHomeTap: () {
        Navigator.of(context).push<void>(
          MaterialPageRoute<void>(
            builder: (_) => BlocProvider.value(
              value: customerCubit,
              child: const CustomerDetailsView(editMode: true),
            ),
          ),
        );
      },
    );

  return replaceCurrent
      ? Navigator.of(context).pushReplacementNamed<T, T>(
          '/orders',
          arguments: routeArguments,
        )
      : Navigator.of(context).pushNamed<T>(
          '/orders',
          arguments: routeArguments,
        );
}
