import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:goodfood_ecosystem/features/customer_order_management/data/models/order_model.dart';
import 'package:goodfood_ecosystem/features/notifications/presentation/widgets/notification_sound_listener.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'core/firebase/firebase_environment.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/theme_cubit.dart';
import 'core/localization/app_locale_cubit.dart';
import 'core/localization/goodfood_localizations.dart';
import 'core/widgets/network_connection_guard.dart';

import 'package:flutter_dotenv/flutter_dotenv.dart';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:goodfood_ecosystem/features/admin/presentation/view/admin_view.dart';
import 'package:goodfood_ecosystem/features/auth/presentation/view/login_view.dart';
import 'package:goodfood_ecosystem/features/auth/presentation/view/forgot_password_view.dart';
import 'package:goodfood_ecosystem/features/auth/presentation/view/role_view.dart';
import 'package:goodfood_ecosystem/features/auth/presentation/view/splash_view.dart';
import 'package:goodfood_ecosystem/features/auth/presentation/view/welcome_view.dart';
import 'package:goodfood_ecosystem/features/auth/presentation/view_model/auth_cubit.dart';
import 'package:goodfood_ecosystem/features/chef/presentation/view/chef_view.dart';
import 'package:goodfood_ecosystem/features/customer_order_management/data/models/order_item_model.dart';
import 'package:goodfood_ecosystem/features/customer_order_management/data/repositry/cart_repo.dart';
import 'package:goodfood_ecosystem/features/customer_order_management/presentation/view/cart_view.dart';
import 'package:goodfood_ecosystem/features/customer_order_management/presentation/view/checkout_view.dart';
import 'package:goodfood_ecosystem/features/customer_order_management/presentation/view/customer_details_view.dart';
import 'package:goodfood_ecosystem/features/customer_order_management/presentation/view/order_confirmed_view.dart';
import 'package:goodfood_ecosystem/features/customer_order_management/presentation/view_model/cart_cubit.dart';
import 'package:goodfood_ecosystem/features/customer_order_management/presentation/view_model/customer_order_cubit.dart';
import 'package:goodfood_ecosystem/features/menu/presentation/view_model/menu_cubit.dart';
import 'package:hive_flutter/adapters.dart';

import 'features/menu/data/repositories/menu_repository.dart';
import 'features/menu/data/services/menu_cache_factory.dart';
import 'features/menu/data/services/menu_remote_service.dart';
import 'features/menu/presentation/view/menu_screen.dart';
import 'features/orders/presentation/view/customer_orders_screen.dart';
import 'features/ratings/presentation/view/customer_feedback_screen.dart';
import 'features/orders/data/repositories/customer_orders_repository.dart';
import 'features/orders/data/services/customer_order_tracking.dart';
import 'core/session/customer_session_service.dart';
import 'core/session/customer_inactivity_guard.dart';

Stream<List<OrderModel>> _watchCurrentSessionOrders(
  CustomerOrdersRepository repository,
) async* {
  final sessionId = await CustomerSessionService.currentSessionId();
  yield* repository.watchTrackedOrders(
    tracking: CustomerOrderTracking.forCurrentDevice(sessionId: sessionId),
  );
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  try {
    await dotenv.load(fileName: ".env");
  } catch (e) {
    debugPrint('.env file not found or empty: $e');
  }

  await FirebaseEnvironment.initialize();

  await Hive.initFlutter();
  Hive.registerAdapter(OrderItemModelAdapter());
  Box<OrderItemModel> cartBox = await Hive.openBox<OrderItemModel>(
    FirebaseEnvironment.useEmulators ? 'cartBox_chef_emulator' : 'cartBox',
  );

  final repository = MenuRepository(
    MenuRemoteService(FirebaseEnvironment.store),
    mealLocalCache: FirebaseEnvironment.useEmulators
        ? null
        : createMenuLocalCache(),
  );

  repository.startSync();

  final cartRepositry = CartRepo(cartBox: cartBox);
  final preferences = await SharedPreferences.getInstance();
  final localeCubit = AppLocaleCubit(preferences);
  runApp(
    MultiBlocProvider(
      providers: [
        BlocProvider(
          create: (context) => AuthCubit(
            secureCustomerFlow: FirebaseEnvironment.useOwnedCustomerOrders,
          ),
        ),
        BlocProvider(create: (_) => localeCubit),
        BlocProvider(create: (_) => ThemeCubit(preferences)),
      ],
      child: MyApp(repository: repository, cartRepo: cartRepositry),
    ),
  );
}

Future<void> openCustomerOrderRating(BuildContext context, String orderId) async {
  await Navigator.of(context).push<bool>(
    MaterialPageRoute<bool>(
      builder: (_) => CustomerFeedbackScreen(orderId: orderId),
    ),
  );
}

class MyApp extends StatelessWidget {
  const MyApp({super.key, required this.repository, required this.cartRepo});

  final MenuRepository repository;
  final CartRepo cartRepo;
  @override
  Widget build(BuildContext context) {
    final locale = context.watch<AppLocaleCubit>().state;
    final fontFamily = locale.languageCode == 'ar' ? 'NotoSansArabic' : 'Arimo';
    return MaterialApp(
      navigatorKey: customerNavigatorKey,
      navigatorObservers: [CustomerRouteObserver()],
      builder: (context, child) => NotificationSoundListener(
        child: NetworkConnectionGuard(
          child: CustomerInactivityGuard(
            child: child ?? const SizedBox.shrink(),
          ),
        ),
      ),
      debugShowCheckedModeBanner: false,
      title: 'Goodfood EcoSystem',
      locale: locale,
      supportedLocales: GoodFoodLocalizations.supportedLocales,
      localizationsDelegates: const [
        GoodFoodLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      theme: AppTheme.light(fontFamily),
      darkTheme: ThemeData(
        useMaterial3: true,
        fontFamily: fontFamily,
        fontFamilyFallback: const ['NotoSansArabic'],
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFFF5B84A),
          brightness: Brightness.dark,
        ),
      ),
      themeMode: context.watch<ThemeCubit?>()?.state ?? ThemeMode.dark,
      themeAnimationDuration: Duration.zero,
      routes: {
        '/orders': (context) {
          final orders = CustomerOrdersRepository(FirebaseEnvironment.store);
          final auth = FirebaseEnvironment.auth;
          return CustomerOrdersScreen(
            watchCustomerId: () =>
                auth.authStateChanges().map((user) => user?.uid),
            cancelOrder: (id, {reason}) =>
                orders.cancelOrder(id, auth, reason: reason),
            confirmDelivery: (id) => orders.confirmDelivery(id, auth),
            onRateMeal: (orderId, _) =>
                openCustomerOrderRating(context, orderId),
            onRateOrder: (orderId) => openCustomerOrderRating(context, orderId),
            loadOrders: () => FirebaseEnvironment.useOwnedCustomerOrders
                ? orders.watchSignedInCustomerOrders(auth)
                : _watchCurrentSessionOrders(orders),
          );
        },
        '/admin': (context) => AdminView(menu: repository),
        '/chef': (context) => ChefView(),
        '/login': (context) => LoginView(),
        '/forgot_password': (context) => const ForgotPasswordView(),
        '/welcome': (context) => WelcomeView(),
        '/role_selection': (context) => RoleView(),
        '/customer_details': (context) => MultiBlocProvider(
          providers: [
            BlocProvider(create: (context) => CustomerOrderCubit()),
            BlocProvider(create: (context) => MenuCubit(repository)),
            BlocProvider(create: (context) => CartCubit(repo: cartRepo)),
          ],
          child: CustomerDetailsView(),
        ),
        '/menu': (context) =>
            MenuScreen(repository: repository, repo: cartRepo),
        '/cart': (context) => CartView(repository: repository),
        '/checkout': (context) =>
            CheckoutView(repository: repository, cartRepo: cartRepo),
        '/order_confirmed': (context) =>
            OrderConfirmedView(repository: repository, cartRepo: cartRepo),
      },
      home: SplashView(),
    );
  }
}
