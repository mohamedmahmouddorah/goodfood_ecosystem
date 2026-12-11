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
import 'features/chef_bot/chef_bot_overlay.dart';
import 'features/chef_bot/chef_order_scope.dart';
import 'features/chef_bot/chef_session_cache.dart';
import 'features/menu/data/services/menu_cache_factory.dart';
import 'features/menu/data/services/menu_remote_service.dart';
import 'features/menu/presentation/view/menu_screen.dart';
import 'features/orders/presentation/view/customer_orders_screen.dart';
import 'features/ratings/presentation/view/customer_feedback_screen.dart';
import 'features/orders/data/repositories/customer_orders_repository.dart';
import 'features/orders/data/services/customer_order_tracking.dart';
import 'core/session/customer_session_service.dart';
import 'core/session/customer_inactivity_guard.dart';
import 'core/session/table_session_service.dart';
import 'features/orders/presentation/view_models/orders_cubit.dart';

Stream<List<OrderModel>> _watchCurrentSessionOrders(
  CustomerOrdersRepository repository,
) async* {
  final sessionId = await CustomerSessionService.currentSessionId();
  yield* repository.watchTrackedOrders(
    tracking: CustomerOrderTracking.forCurrentDevice(sessionId: sessionId),
  );
}

/// Bind the existing customer read APIs to the identity that opened this chat.
/// The chatbot cannot create a login, a table session, or an order lookup.
OrdersLoader _openChefOrderScope() {
  final auth = FirebaseEnvironment.auth;
  final user = auth.currentUser;
  final uid = user?.uid;
  final owned = FirebaseEnvironment.useOwnedCustomerOrders;
  final guest = user?.isAnonymous ?? true;
  final session = TableSessionService.instance.sessionInfo;
  final sessionId = session.value.isActive ? session.value.sessionId : null;
  return ChefOrderScope(
    customerId: uid,
    sessionId: sessionId,
    owned: owned,
    guest: guest,
    isCurrent: () =>
        auth.currentUser?.uid == uid &&
        (sessionId == null ||
            session.value.isActive && session.value.sessionId == sessionId),
    loadOrders: () {
      final repository = CustomerOrdersRepository(FirebaseEnvironment.store);
      return owned
          ? repository.watchCustomerOrders(auth)
          : repository.watchTrackedOrders(
              tracking: CustomerOrderTracking.forCurrentDevice(
                sessionId: sessionId!,
              ),
            );
    },
    watchIdentity: auth.authStateChanges,
    sessionChanges: session,
  ).watch;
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
      child: MyApp(
        repository: repository,
        cartRepo: cartRepositry,
        chefSessionCache: ChefSessionCache(preferences, () {
          final uid = FirebaseEnvironment.auth.currentUser?.uid;
          final table = TableSessionService.instance.sessionInfo.value;
          return '${uid ?? ''}:${table.isActive ? table.sessionId : ''}';
        }),
      ),
    ),
  );
}

Future<void> openCustomerOrderRating(
  BuildContext context,
  String orderId,
) async {
  await Navigator.of(context).push<bool>(
    MaterialPageRoute<bool>(
      settings: const ChefBotCustomerRoute(),
      builder: (_) => CustomerFeedbackScreen(orderId: orderId),
    ),
  );
}

class MyApp extends StatefulWidget {
  const MyApp({
    super.key,
    required this.repository,
    required this.cartRepo,
    this.chefSessionCache,
  });

  final MenuRepository repository;
  final CartRepo cartRepo;
  final ChefSessionCache? chefSessionCache;

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  final _customerRoutes = CustomerRouteObserver();
  final _chefBotRoutes = ChefBotRouteObserver();

  @override
  void dispose() {
    _chefBotRoutes.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final repository = widget.repository;
    final cartRepo = widget.cartRepo;
    final locale = context.watch<AppLocaleCubit>().state;
    final fontFamily = locale.languageCode == 'ar' ? 'NotoSansArabic' : 'Arimo';
    return MaterialApp(
      navigatorKey: customerNavigatorKey,
      navigatorObservers: [_customerRoutes, _chefBotRoutes],
      builder: (context, child) => NotificationSoundListener(
        child: NetworkConnectionGuard(
          child: CustomerInactivityGuard(
            child: ChefBotOverlay(
              routes: _chefBotRoutes,
              repository: repository,
              createOrderLoader: _openChefOrderScope,
              sessionCache: widget.chefSessionCache,
              child: child ?? const SizedBox.shrink(),
            ),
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
            BlocProvider(create: (context) => CartCubit(repo: cartRepo, menuRepository: repository)),
          ],
          child: ChefBotCartScope(child: CustomerDetailsView()),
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
