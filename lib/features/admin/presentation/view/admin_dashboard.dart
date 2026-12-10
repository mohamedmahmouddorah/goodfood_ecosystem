import 'package:goodfood_ecosystem/core/theme/light_colors.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../../../core/firebase/firebase_environment.dart';

import '../../../../core/localization/goodfood_localizations.dart';
import '../../../chef_management/presentation/view/chef_management_screen.dart';
import '../../../customer_order_management/data/models/order_model.dart';
import '../../../menu/data/repositories/menu_repository.dart';
import '../../../menu/presentation/view/menu_management_screen.dart';
import '../../../menu/presentation/widgets/menu_palette.dart';
import '../view_model/admin_orders_cubit.dart';
import 'admin_orders_view.dart';
import 'admin_device_assignments_screen.dart';
import 'admin_table_sessions_screen.dart';
import '../widgets/admin_widgets.dart';
import '../../../staff_profile/presentation/view/staff_profile_screen.dart';
import '../../../notifications/data/models/app_notification.dart';
import '../../../notifications/presentation/widgets/notification_bell_button.dart';

class AdminDashboard extends StatefulWidget {
  const AdminDashboard({super.key, required this.menu});

  final MenuRepository menu;

  @override
  State<AdminDashboard> createState() => _AdminDashboardState();
}

class _AdminDashboardState extends State<AdminDashboard> {
  String _selectedPeriod = 'Today';
  String _selectedAnalytics = 'Revenue';
  int _selectedNavIndex = 0;

  void _onNavTap(int index) {
    if (index == _selectedNavIndex) return;
    setState(() => _selectedNavIndex = index);

    switch (index) {
      case 1:
        Navigator.of(context)
            .push(
              MaterialPageRoute<void>(builder: (_) => const AdminOrdersView()),
            )
            .then((_) {
              if (mounted) setState(() => _selectedNavIndex = 0);
            });
        break;
      case 2:
        Navigator.of(context)
            .push(
              MaterialPageRoute<void>(
                builder: (_) => MenuManagementScreen(repository: widget.menu),
              ),
            )
            .then((_) {
              if (mounted) setState(() => _selectedNavIndex = 0);
            });
        break;
      case 3:
        Navigator.of(context)
            .push(
              MaterialPageRoute<void>(
                builder: (_) => const ChefManagementScreen(),
              ),
            )
            .then((_) {
              if (mounted) setState(() => _selectedNavIndex = 0);
            });
        break;
      case 4:
        Navigator.of(context)
            .push(
              MaterialPageRoute<void>(
                builder: (_) => const StaffProfileScreen(role: 'Admin'),
              ),
            )
            .then((_) {
              if (mounted) setState(() => _selectedNavIndex = 0);
            });
        break;
      default:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final name = context.watch<String>();

    return Scaffold(
      backgroundColor: adminBackground.inTheme(context, LightColors.background),
      appBar: AppBar(
        backgroundColor: adminBackground.inTheme(
          context,
          LightColors.background,
        ),
        elevation: 0,
        titleSpacing: 8,
        automaticallyImplyLeading: false,
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: const Color(
                    0xFFD4A359,
                  ).inTheme(context, LightColors.gold),
                  width: 1.5,
                ),
                color: const Color(
                  0xFF131922,
                ).inTheme(context, LightColors.surface),
              ),
              child: Icon(
                Icons.person_outline,
                color: const Color(
                  0xFFD4A359,
                ).inTheme(context, LightColors.goldText),
                size: 18,
              ),
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'GoodFood',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: Colors.white.inTheme(context, LightColors.text),
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Text(
                    'RESTAURANT',
                    style: TextStyle(
                      color: const Color(
                        0xFFD4A359,
                      ).inTheme(context, LightColors.goldText),
                      fontSize: 8,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 1.5,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: const [NotificationBellButton(role: NotificationRole.admin)],
      ),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: const Color(0xFF101820).inTheme(context, LightColors.surface),
          border: Border(
            top: BorderSide(
              color: const Color(
                0xFF24313D,
              ).inTheme(context, LightColors.border),
            ),
          ),
        ),
        padding: const EdgeInsets.fromLTRB(8, 9, 8, 10),
        child: SafeArea(
          top: false,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _buildNavItem(0, Icons.home_outlined, Icons.home, 'Home'),
              _buildNavItem(
                1,
                Icons.receipt_long_outlined,
                Icons.receipt_long,
                'Orders',
              ),
              _buildNavItem(
                2,
                Icons.restaurant_menu_outlined,
                Icons.restaurant_menu,
                'Menu',
              ),
              _buildNavItem(3, Icons.groups_outlined, Icons.groups, 'Chefs'),
              _buildNavItem(4, Icons.person_outline, Icons.person, 'Profile'),
            ],
          ),
        ),
      ),
      body: AdminPageWidth(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Admin header label
              AppText(
                'GoodFood Admin Dashboard',
                style: TextStyle(
                  color: const Color(
                    0xFF546373,
                  ).inTheme(context, LightColors.secondaryText),
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 12),

              // Greeting Section
              AppText(
                'Good Morning, Admin',
                style: TextStyle(
                  color: Colors.white.inTheme(context, LightColors.text),
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 4),
              AppText(
                name.isEmpty
                    ? "Here's what's happening at your restaurant"
                    : "Welcome, $name",
                style: TextStyle(
                  color: const Color(
                    0xFF7E8B9B,
                  ).inTheme(context, LightColors.secondaryText),
                  fontSize: 14,
                ),
              ),
              if (name.isNotEmpty) ...[
                const SizedBox(height: 2),
                AppText(
                  "Here's what's happening at your restaurant",
                  style: TextStyle(
                    color: const Color(
                      0xFF7E8B9B,
                    ).inTheme(context, LightColors.secondaryText),
                    fontSize: 13,
                  ),
                ),
              ],
              const SizedBox(height: 20),

              // 3 Stat Cards (Total Orders, Prep Time, Avg. Rating)
              BlocBuilder<AdminOrdersCubit, AdminOrdersState>(
                builder: (context, state) => AdminOrderContent(
                  state: state,
                  builder: (orders) =>
                      _buildStatCards(context, state, orders.length),
                ),
              ),
              const SizedBox(height: 20),

              // Live revenue is based exclusively on paid orders.
              _buildAnalytics(context),
              const SizedBox(height: 20),

              // Top Rated Meals Section
              _buildTopRatedMealsSection(context),
              const SizedBox(height: 24),

              // Quick Actions Section
              const AdminSectionTitle('Quick actions'),
              AdminTiles(
                minimumWidth: 200,
                children: [
                  _Action(
                    'Manage Orders',
                    Icons.receipt_long_outlined,
                    const AdminOrdersView(),
                  ),
                  _Action(
                    'Manage Menu',
                    Icons.restaurant_menu,
                    MenuManagementScreen(repository: widget.menu),
                  ),
                  _Action(
                    'Manage Chefs',
                    Icons.people_outline,
                    const ChefManagementScreen(),
                  ),
                  _Action(
                    'Tablet Assignments',
                    Icons.tablet_mac_outlined,
                    const AdminDeviceAssignmentsScreen(),
                  ),
                  _Action(
                    'Table Sessions',
                    Icons.table_chart_outlined,
                    const AdminTableSessionsScreen(),
                  ),
                ],
              ),
              const SizedBox(height: 24),

              // Recent Orders & Kitchen Overview
              BlocBuilder<AdminOrdersCubit, AdminOrdersState>(
                builder: (context, state) {
                  if (state.orders == null) return const SizedBox.shrink();
                  return LayoutBuilder(
                    builder: (context, constraints) {
                      final recent = _OrderSection(
                        title: 'Recent Orders',
                        orders: state.orders!.take(2),
                        empty: 'No orders yet.',
                        destination: const AdminOrdersView(),
                      );
                      final kitchen = _OrderSection(
                        title: 'Kitchen Overview',
                        orders: state.kitchen,
                        empty: 'No orders in the kitchen queue.',
                        compact: true,
                        destination: const AdminOrdersView(kitchenOnly: true),
                      );
                      if (constraints.maxWidth < 840) {
                        return Column(
                          children: [
                            recent,
                            const SizedBox(height: 24),
                            kitchen,
                          ],
                        );
                      }
                      return Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(child: recent),
                          const SizedBox(width: 16),
                          Expanded(child: kitchen),
                        ],
                      );
                    },
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildNavItem(
    int index,
    IconData iconOutline,
    IconData iconFilled,
    String label,
  ) {
    final isSelected = _selectedNavIndex == index;
    final color = isSelected
        ? const Color(0xFFE5A93C).inTheme(context, LightColors.gold)
        : const Color(0xFF6B7888).inTheme(context, LightColors.secondaryText);

    return InkWell(
      onTap: () => _onNavTap(index),
      borderRadius: BorderRadius.circular(10),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(isSelected ? iconFilled : iconOutline, color: color, size: 22),
            const SizedBox(height: 2),
            AppText(
              label,
              style: TextStyle(
                color: color,
                fontSize: 11,
                fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
              ),
            ),
          ],
        ),
      ),
    );
  }

  FirebaseFirestore get _ratingsStore =>
      context.read<FirebaseFirestore?>() ?? FirebaseEnvironment.store;

  Widget _buildStatCards(
    BuildContext context,
    AdminOrdersState state,
    int total,
  ) {
    final displayTotal = (state.orders != null && state.orders!.isNotEmpty)
        ? total
        : (state.orders != null && state.orders!.isEmpty ? 0 : 124);

    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 390;
        final completedOrders = (state.orders ?? const <OrderModel>[])
            .where((order) => order.acceptedAt != null && order.readyAt != null)
            .toList();
        final averagePrepMinutes = completedOrders.isEmpty
            ? null
            : completedOrders.fold<int>(
                    0,
                    (sum, order) =>
                        sum +
                        order.readyAt!.difference(order.acceptedAt!).inMinutes,
                  ) /
                  completedOrders.length;
        final prepValue = averagePrepMinutes == null
            ? '—'
            : '${averagePrepMinutes.round()} min';
        final cards = <Widget>[
          _StatCard(
            title: 'Total Orders',
            value: MaterialLocalizations.of(
              context,
            ).formatDecimal(displayTotal),
            trend: 'Live orders',
            valueColor: const Color(
              0xFF55D6B0,
            ).inTheme(context, LightColors.success),
            trendColor: const Color(
              0xFF8295A7,
            ).inTheme(context, LightColors.secondaryText),
          ),
          _StatCard(
            title: 'Prep Time',
            value: prepValue,
            trend: '${completedOrders.length} completed',
            valueColor: const Color(
              0xFF55D6B0,
            ).inTheme(context, LightColors.success),
            trendColor: const Color(
              0xFF8295A7,
            ).inTheme(context, LightColors.secondaryText),
          ),
        ];
        final ratingCard = StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: _ratingsStore.collection('ratings').snapshots(),
          builder: (context, snapshot) {
            final docs = snapshot.data?.docs ?? const [];
            final values = docs
                .map((doc) => doc.data()['overallRating'])
                .whereType<num>()
                .toList();
            final average = values.isEmpty
                ? '—'
                : (values.fold<double>(0, (sum, value) => sum + value) /
                          values.length)
                      .toStringAsFixed(1);
            return _StatCard(
              title: 'Avg. Rating',
              value: average,
              trend: '${values.length} reviews',
              valueColor: const Color(
                0xFFFFC45C,
              ).inTheme(context, LightColors.goldText),
              trendColor: const Color(
                0xFF8295A7,
              ).inTheme(context, LightColors.secondaryText),
            );
          },
        );
        return Row(
          children: [
            Expanded(child: cards[0]),
            SizedBox(width: compact ? 6 : 10),
            Expanded(child: cards[1]),
            SizedBox(width: compact ? 6 : 10),
            Expanded(child: ratingCard),
          ],
        );
      },
    );
  }

  Widget _buildOrdersOverviewCard(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF14212B).inTheme(context, LightColors.surface),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: const Color(0xFF263744).inTheme(context, LightColors.border),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            runSpacing: 8,
            children: [
              AppText(
                'Orders Overview',
                style: TextStyle(
                  color: Colors.white.inTheme(context, LightColors.text),
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
              Wrap(
                spacing: 6,
                runSpacing: 4,
                children: [
                  _buildPeriodTab('Today'),
                  _buildPeriodTab('Week'),
                  _buildPeriodTab('Month'),
                ],
              ),
            ],
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 140,
            child: CustomPaint(
              painter: _OrdersChartPainter(
                period: _selectedPeriod,
                light: context.usesLightColors,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPeriodTab(String label) {
    final isSelected = _selectedPeriod == label;
    return GestureDetector(
      onTap: () => setState(() => _selectedPeriod = label),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: isSelected
              ? const Color(0xFF1E2836).inTheme(context, LightColors.border)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(6),
        ),
        child: AppText(
          label,
          style: TextStyle(
            color: isSelected
                ? Colors.white.inTheme(context, LightColors.text)
                : const Color(
                    0xFF7E8B9B,
                  ).inTheme(context, LightColors.secondaryText),
            fontSize: 12,
            fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
          ),
        ),
      ),
    );
  }

  Widget _buildAnalytics(BuildContext context) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: FirebaseEnvironment.store.collection('orders').snapshots(),
      builder: (context, snapshot) {
        final now = DateTime.now();
        final today = DateTime(now.year, now.month, now.day);
        final start = _selectedPeriod == 'Today'
            ? today
            : _selectedPeriod == 'Week'
                ? today.subtract(const Duration(days: 6))
                : today.subtract(const Duration(days: 29));
        final end = today.add(const Duration(days: 1));
        final orders = (snapshot.data?.docs ?? const [])
            .where((doc) {
              final data = doc.data();
              final raw = data['created_at'] ?? data['createdAt'];
              final date = raw is Timestamp ? raw.toDate() : null;
              return date != null && !date.isBefore(start) && date.isBefore(end);
            })
            .toList();

        final paidOrders = orders.where((doc) =>
            doc.data()['payment_status'] == 'paid').toList();
        final unpaidCount = orders.length - paidOrders.length;
        final revenue = paidOrders.fold<double>(0, (sum, doc) {
          final data = doc.data();
          final amount = data['total'] ?? data['totalAmount'] ?? 0;
          return sum + (amount is num ? amount.toDouble() : 0);
        });

        final customerOrders = <String, int>{};
        for (final doc in orders) {
          final data = doc.data();
          final customerId = (data['customerId'] ?? data['customer_id'])?.toString().trim();
          final sessionId = data['sessionId']?.toString().trim();
          final customerName = (data['client_name'] ?? data['customerName'])?.toString().trim();
          final key = (customerId != null && customerId.isNotEmpty)
              ? 'customer:$customerId'
              : (sessionId != null && sessionId.isNotEmpty)
                  ? 'session:$sessionId'
                  : (customerName != null && customerName.isNotEmpty)
                      ? 'name:$customerName'
                      : null;
          if (key != null) customerOrders.update(key, (count) => count + 1, ifAbsent: () => 1);
        }
        final uniqueCustomers = customerOrders.length;
        final repeatCustomers = customerOrders.values.where((count) => count > 1).length;
        final averageSpend = uniqueCustomers == 0 ? 0.0 : revenue / uniqueCustomers;

        // Average preparation time uses completed preparation intervals only.
        // Orders without both acceptedAt and readyAt timestamps are excluded.
        final prepDurations = <double>[];
        for (final doc in orders) {
          final data = doc.data();
          final acceptedRaw = data['acceptedAt'] ?? data['accepted_at'];
          final readyRaw = data['readyAt'] ?? data['ready_at'];
          if (acceptedRaw is Timestamp && readyRaw is Timestamp) {
            final minutes = readyRaw.toDate().difference(acceptedRaw.toDate()).inSeconds / 60;
            if (minutes >= 0) prepDurations.add(minutes);
          }
        }
        final averagePrepMinutes = prepDurations.isEmpty
            ? null
            : prepDurations.reduce((a, b) => a + b) / prepDurations.length;
        final averagePrepLabel = averagePrepMinutes == null
            ? '—'
            : '${averagePrepMinutes.round()} min';

        final statusCounts = <String, int>{
          'pending': 0,
          'preparing': 0,
          'ready': 0,
          'delivered': 0,
          'canceled': 0,
        };
        for (final doc in orders) {
          final status = doc.data()['status']?.toString().toLowerCase() ?? '';
          if (statusCounts.containsKey(status)) statusCounts[status] = statusCounts[status]! + 1;
        }

        // Today is plotted hour-by-hour; Week and Month remain daily trends.
        final chartPoints = _selectedPeriod == 'Today'
            ? List<DateTime>.generate(
                24,
                (hour) => today.add(Duration(hours: hour)),
              )
            : List<DateTime>.generate(
                end.difference(start).inDays,
                (index) => start.add(Duration(days: index)),
              );
        final bucketKeys = chartPoints
            .map((date) => _analyticsBucketKey(date, _selectedPeriod))
            .toList();
        final dailyRevenue = <String, double>{
          for (final key in bucketKeys) key: 0,
        };
        final dailyOrders = <String, int>{
          for (final key in bucketKeys) key: 0,
        };
        final dailyCustomers = <String, Set<String>>{
          for (final key in bucketKeys) key: <String>{},
        };
        final dailyStatuses = <String, Map<String, int>>{
          for (final key in bucketKeys)
            key: {for (final status in statusCounts.keys) status: 0},
        };
        for (final doc in orders) {
          final data = doc.data();
          final rawDate = data['created_at'] ?? data['createdAt'];
          if (rawDate is! Timestamp) continue;
          final key = _analyticsBucketKey(rawDate.toDate(), _selectedPeriod);
          if (!dailyOrders.containsKey(key)) continue;
          dailyOrders[key] = dailyOrders[key]! + 1;
          final status = data['status']?.toString().toLowerCase() ?? '';
          if (dailyStatuses[key]!.containsKey(status)) {
            dailyStatuses[key]![status] = dailyStatuses[key]![status]! + 1;
          }
          if (data['payment_status'] == 'paid') {
            final amount = data['total'] ?? data['totalAmount'] ?? 0;
            if (amount is num) dailyRevenue[key] = dailyRevenue[key]! + amount.toDouble();
          }
          final customerId = (data['customerId'] ?? data['customer_id'])?.toString().trim();
          final sessionId = data['sessionId']?.toString().trim();
          final customerName = (data['client_name'] ?? data['customerName'])?.toString().trim();
          final customerKey = (customerId != null && customerId.isNotEmpty)
              ? 'customer:$customerId'
              : (sessionId != null && sessionId.isNotEmpty)
                  ? 'session:$sessionId'
                  : (customerName != null && customerName.isNotEmpty)
                      ? 'name:$customerName'
                      : null;
          if (customerKey != null) dailyCustomers[key]!.add(customerKey);
        }

        final selectedColor = const Color(0xFFE5A93C);
        final chartLabels = chartPoints.map((date) => _analyticsBucketLabel(date, _selectedPeriod)).toList();
        return AdminPanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const AdminSectionTitle('Analytics'),
              const SizedBox(height: 12),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                child: Row(
                  children: [
                    for (final mode in ['Revenue', 'Customers', 'Orders Overview'])
                      Padding(
                        padding: const EdgeInsets.only(right: 7),
                        child: ChoiceChip(
                          label: Text(mode),
                          selected: _selectedAnalytics == mode,
                          onSelected: (_) => setState(() => _selectedAnalytics = mode),
                          selectedColor: selectedColor.withValues(alpha: .20),
                          backgroundColor: const Color(0xFF101B24).inTheme(context, LightColors.background),
                          labelStyle: TextStyle(
                            color: _selectedAnalytics == mode
                                ? selectedColor
                                : Colors.white.inTheme(context, LightColors.secondaryText),
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                          side: BorderSide(
                            color: _selectedAnalytics == mode
                                ? selectedColor.withValues(alpha: .65)
                                : const Color(0xFF344653).inTheme(context, LightColors.border),
                          ),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          showCheckmark: false,
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                child: Row(
                  children: [
                    for (final period in ['Today', 'Week', 'Month'])
                      Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: _buildPeriodTab(period),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              if (snapshot.hasError)
                const Text('Analytics could not be loaded.', style: TextStyle(color: Colors.redAccent, fontSize: 12))
              else if (!snapshot.hasData)
                const Center(child: Padding(
                  padding: EdgeInsets.all(20),
                  child: CircularProgressIndicator(),
                ))
              else if (_selectedAnalytics == 'Revenue') ...[
                LayoutBuilder(builder: (context, constraints) {
                  final compact = constraints.maxWidth < 390;
                  return Row(children: [
                    Expanded(child: _analyticsMetric(
                      context, 'Paid revenue', '\$${revenue.toStringAsFixed(2)}',
                      Icons.payments_outlined, const Color(0xFF36B879),
                    )),
                    SizedBox(width: compact ? 8 : 12),
                    Expanded(child: _analyticsMetric(
                      context, 'Paid orders', '${paidOrders.length}',
                      Icons.check_circle_outline_rounded, const Color(0xFF36B879),
                    )),
                  ]);
                }),
                const SizedBox(height: 10),
                _analyticsMetric(
                  context, 'Unpaid orders', '$unpaidCount',
                  Icons.pending_actions_rounded, const Color(0xFFE05D5D),
                ),
                const SizedBox(height: 14),
                const AppText('Revenue in selected period', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                const SizedBox(height: 8),
                Text(
                  'Only confirmed paid orders are included in revenue.',
                  style: TextStyle(color: const Color(0xFF8295A7).inTheme(context, LightColors.secondaryText), fontSize: 10),
                ),
                const SizedBox(height: 12),
                _AnalyticsChart(
                  title: 'Revenue trend',
                  subtitle: _selectedPeriod == 'Today' ? 'Paid revenue by hour' : 'Paid revenue by day',
                  labels: chartLabels,
                  series: [
                    _AnalyticsChartSeries(
                      label: 'Revenue',
                      color: const Color(0xFF36B879),
                      values: [for (final key in bucketKeys) dailyRevenue[key] ?? 0],
                    ),
                  ],
                  lineChart: true,
                  valuePrefix: '\$ ',
                ),
              ] else if (_selectedAnalytics == 'Customers') ...[
                Row(children: [
                  Expanded(child: _analyticsMetric(
                    context, 'Identified customers', '$uniqueCustomers',
                    Icons.people_alt_outlined, const Color(0xFF55B9D6),
                  )),
                  const SizedBox(width: 10),
                  Expanded(child: _analyticsMetric(
                    context, 'Repeat customers', '$repeatCustomers',
                    Icons.repeat_rounded, const Color(0xFFB18AE5),
                  )),
                ]),
                const SizedBox(height: 10),
                _analyticsMetric(
                  context, 'Avg. paid spend / customer',
                  '\$${averageSpend.toStringAsFixed(2)}',
                  Icons.account_balance_wallet_outlined, const Color(0xFFE5A93C),
                ),
                const SizedBox(height: 9),
                Text(
                  'Customer counts use customer ID, session ID, or customer name when available. Orders without an identifier are excluded from unique-customer counts.',
                  style: TextStyle(color: const Color(0xFF8295A7).inTheme(context, LightColors.secondaryText), fontSize: 10),
                ),
                const SizedBox(height: 12),
                _AnalyticsChart(
                  title: 'Customer trend',
                  subtitle: _selectedPeriod == 'Today' ? 'Identified unique customers by hour' : 'Identified unique customers by day',
                  labels: chartLabels,
                  series: [
                    _AnalyticsChartSeries(
                      label: 'Customers',
                      color: const Color(0xFF55B9D6),
                      values: [for (final key in bucketKeys) (dailyCustomers[key]?.length ?? 0).toDouble()],
                    ),
                  ],
                  lineChart: true,
                ),
              ] else ...[
                Row(children: [
                  Expanded(child: _analyticsMetric(
                    context, 'Avg. prep time', averagePrepLabel,
                    Icons.timer_outlined, const Color(0xFF55B9D6),
                  )),
                  const SizedBox(width: 10),
                  Expanded(child: _analyticsMetric(
                    context, 'Delivered', '${statusCounts['delivered']}',
                    Icons.task_alt_rounded, const Color(0xFF36B879),
                  )),
                ]),
                const SizedBox(height: 6),
                Text(
                  '${prepDurations.length} completed preparations included',
                  style: TextStyle(
                    color: const Color(0xFF8295A7).inTheme(context, LightColors.secondaryText),
                    fontSize: 10,
                  ),
                ),
                const SizedBox(height: 12),
                const AppText('Order status breakdown', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                const SizedBox(height: 8),
                for (final entry in statusCounts.entries)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(children: [
                      Expanded(child: Text(
                        entry.key[0].toUpperCase() + entry.key.substring(1),
                        style: TextStyle(color: Colors.white.inTheme(context, LightColors.text), fontSize: 12),
                      )),
                      Text('${entry.value}', style: TextStyle(color: selectedColor, fontSize: 12, fontWeight: FontWeight.w800)),
                    ]),
                  ),
                const Divider(height: 16),
                Row(children: [
                  Expanded(child: Text('Paid: ${paidOrders.length}', style: const TextStyle(color: Color(0xFF36B879), fontSize: 11, fontWeight: FontWeight.w700))),
                  Expanded(child: Text('Unpaid: $unpaidCount', style: const TextStyle(color: Color(0xFFE05D5D), fontSize: 11, fontWeight: FontWeight.w700))),
                ]),
                const SizedBox(height: 14),
                _AnalyticsChart(
                  title: 'Orders trend',
                  subtitle: _selectedPeriod == 'Today' ? 'Hourly orders by status' : 'Daily orders by status',
                  labels: chartLabels,
                  series: [
                    _AnalyticsChartSeries(label: 'Total', color: const Color(0xFFEAF0F4), values: [for (final key in bucketKeys) (dailyOrders[key] ?? 0).toDouble()]),
                    _AnalyticsChartSeries(label: 'Pending', color: const Color(0xFFE5A93C), values: [for (final key in bucketKeys) (dailyStatuses[key]?['pending'] ?? 0).toDouble()]),
                    _AnalyticsChartSeries(label: 'Preparing', color: const Color(0xFF55B9D6), values: [for (final key in bucketKeys) (dailyStatuses[key]?['preparing'] ?? 0).toDouble()]),
                    _AnalyticsChartSeries(label: 'Ready', color: const Color(0xFFB18AE5), values: [for (final key in bucketKeys) (dailyStatuses[key]?['ready'] ?? 0).toDouble()]),
                    _AnalyticsChartSeries(label: 'Delivered', color: const Color(0xFF36B879), values: [for (final key in bucketKeys) (dailyStatuses[key]?['delivered'] ?? 0).toDouble()]),
                    _AnalyticsChartSeries(label: 'Canceled', color: const Color(0xFFE05D5D), values: [for (final key in bucketKeys) (dailyStatuses[key]?['canceled'] ?? 0).toDouble()]),
                  ],
                  lineChart: true,
                ),
              ],
            ],
          ),
        );
      },
    );
  }

  String _analyticsBucketKey(DateTime date, String period) {
    final dayKey =
        '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
    if (period == 'Today') {
      return '$dayKey-${date.hour.toString().padLeft(2, '0')}';
    }
    return dayKey;
  }

  String _analyticsBucketLabel(DateTime date, String period) {
    if (period == 'Today') {
      return '${date.hour.toString().padLeft(2, '0')}:00';
    }
    return '${date.day}/${date.month}';
  }

  Widget _analyticsMetric(
    BuildContext context,
    String label,
    String value,
    IconData icon,
    Color accent,
  ) {
    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: const Color(0xFF101B24).inTheme(context, LightColors.background),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFF344653).inTheme(context, LightColors.border)),
      ),
      child: Row(children: [
        Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(color: accent.withValues(alpha: .13), borderRadius: BorderRadius.circular(10)),
          child: Icon(icon, color: accent, size: 18),
        ),
        const SizedBox(width: 9),
        Expanded(child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(value, maxLines: 1, overflow: TextOverflow.ellipsis,
              style: TextStyle(color: Colors.white.inTheme(context, LightColors.text), fontSize: 17, fontWeight: FontWeight.w800)),
            const SizedBox(height: 2),
            Text(label, maxLines: 2, overflow: TextOverflow.ellipsis,
              style: TextStyle(color: const Color(0xFF8295A7).inTheme(context, LightColors.secondaryText), fontSize: 10)),
          ],
        )),
      ]),
    );
  }

  void _showFeedbackDetails(BuildContext context, Map<String, dynamic> data, String id) {
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => AdminFeedbackDetailsScreen(data: data, documentId: id),
    ));
  }

  Widget _buildTopRatedMealsSection(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const AdminSectionTitle('Recent Customer Feedback'),
            TextButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const AdminAllFeedbackScreen()),
              ),
              child: const Text('View More'),
            ),
          ],
        ),
        const SizedBox(height: 10),
        StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: _ratingsStore
              .collection('ratings')
              .orderBy('createdAt', descending: true)
              .limit(2)
              .snapshots(),
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return const AdminPanel(
                child: AdminMessage(message: 'Feedback could not be loaded.'),
              );
            }
            if (!snapshot.hasData) {
              return const AdminPanel(
                child: Center(child: CircularProgressIndicator()),
              );
            }
            final docs = snapshot.data!.docs;
            if (docs.isEmpty) {
              return const AdminPanel(
                child: AdminMessage(message: 'No customer feedback yet.'),
              );
            }
            return AdminPanel(
              child: Column(
                children: [
                  for (var i = 0; i < docs.length; i++) ...[
                    if (i > 0)
                      Divider(
                        color: const Color(
                          0xFF263744,
                        ).inTheme(context, LightColors.border),
                        height: 18,
                      ),
                    InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () => _showFeedbackDetails(context, docs[i].data(), docs[i].id),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            color: const Color(0xFFFFC45C)
                                .inTheme(context, LightColors.gold)
                                .withOpacity(.13),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(
                            Icons.rate_review_outlined,
                            color: const Color(
                              0xFFFFC45C,
                            ).inTheme(context, LightColors.goldText),
                            size: 19,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Order #${docs[i].data()['orderId'] ?? docs[i].id}',
                                style: TextStyle(
                                  color: Colors.white.inTheme(
                                    context,
                                    LightColors.text,
                                  ),
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                (docs[i].data()['notes'] as String?)
                                            ?.trim()
                                            .isNotEmpty ==
                                        true
                                    ? docs[i].data()['notes'] as String
                                    : 'No written comment',
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: const Color(
                                    0xFF91A0AE,
                                  ).inTheme(context, LightColors.secondaryText),
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.star,
                              color: const Color(
                                0xFFFFC45C,
                              ).inTheme(context, LightColors.goldText),
                              size: 15,
                            ),
                            Text(
                              '${docs[i].data()['overallRating'] ?? '—'}/5',
                              style: TextStyle(
                                color: const Color(
                                  0xFFFFC45C,
                                ).inTheme(context, LightColors.goldText),
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                      ),
                    ),
                  ],
                ],
              ),
            );
          },
        ),
      ],
    );
  }
}

class AdminAllFeedbackScreen extends StatelessWidget {
  const AdminAllFeedbackScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = FirebaseEnvironment.store;
    return Scaffold(
      appBar: AppBar(title: const Text('All Customer Feedback')),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: store.collection('ratings').orderBy('createdAt', descending: true).snapshots(),
        builder: (context, snapshot) {
          if (snapshot.hasError) return const Center(child: Text('Feedback could not be loaded.'));
          if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
          final docs = snapshot.data!.docs;
          if (docs.isEmpty) return const Center(child: Text('No customer feedback yet.'));
          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: docs.length,
            separatorBuilder: (_, __) => const SizedBox(height: 10),
            itemBuilder: (context, index) {
              final doc = docs[index];
              final data = doc.data();
              final rating = data['overallRating'] ?? '—';
              final note = (data['notes'] ?? '').toString().trim();
              return Card(
                child: ListTile(
                  leading: const Icon(Icons.rate_review_outlined),
                  title: Text('Order #${data['orderId'] ?? doc.id}'),
                  subtitle: Text(note.isEmpty ? 'No written comment' : note,
                    maxLines: 2, overflow: TextOverflow.ellipsis),
                  trailing: Text('★ $rating/5'),
                  onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
                    builder: (_) => AdminFeedbackDetailsScreen(data: data, documentId: doc.id),
                  )),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

class _RevenueMetric extends StatelessWidget {
  const _RevenueMetric({required this.label, required this.amount, required this.orders});
  final String label; final double amount; final int orders;
  @override Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(color: const Color(0xFF18232D), borderRadius: BorderRadius.circular(12)),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(label, style: const TextStyle(color: Colors.white70, fontSize: 11)),
      const SizedBox(height: 6),
      Text('\$${amount.toStringAsFixed(2)}', style: const TextStyle(color: Color(0xFFFFC45C), fontSize: 20, fontWeight: FontWeight.w800)),
      Text('$orders paid orders', style: const TextStyle(color: Colors.white54, fontSize: 10)),
    ]),
  );
}

class _RevenueCountMetric extends StatelessWidget {
  const _RevenueCountMetric({required this.label, required this.count});
  final String label;
  final int count;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: const Color(0xFF18232D),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(label, style: const TextStyle(color: Colors.white70, fontSize: 11)),
      const SizedBox(height: 6),
      Text('$count', style: const TextStyle(color: Color(0xFFFFC45C), fontSize: 22, fontWeight: FontWeight.w800)),
      const Text('Successfully paid', style: TextStyle(color: Colors.white54, fontSize: 10)),
    ]),
  );
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.title,
    required this.value,
    required this.trend,
    required this.valueColor,
    required this.trendColor,
  });

  final String title;
  final String value;
  final String trend;
  final Color valueColor;
  final Color trendColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 11),
      decoration: BoxDecoration(
        color: const Color(0xFF131922).inTheme(context, LightColors.surface),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: const Color(0xFF1E2836).inTheme(context, LightColors.border),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: AppText(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: const Color(
                  0xFF7E8B9B,
                ).inTheme(context, LightColors.secondaryText),
                fontSize: 12,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: TextStyle(
                color: valueColor,
                fontSize: 22,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              trend,
              style: TextStyle(
                color: trendColor,
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _OrdersChartPainter extends CustomPainter {
  final String period;

  final bool light;

  const _OrdersChartPainter({required this.period, required this.light});

  @override
  void paint(Canvas canvas, Size size) {
    const leftMargin = 26.0;
    const bottomMargin = 22.0;

    final chartWidth = size.width - leftMargin;
    final chartHeight = size.height - bottomMargin;

    if (chartWidth <= 0 || chartHeight <= 0) return;

    final yLabels = ['10', '8', '6', '4', '2', '0'];
    final textStyle = TextStyle(
      color: light ? LightColors.secondaryText : const Color(0xFF546373),
      fontSize: 10,
      fontWeight: FontWeight.w500,
    );

    for (int i = 0; i < yLabels.length; i++) {
      final y = (chartHeight / (yLabels.length - 1)) * i;
      final span = TextSpan(text: yLabels[i], style: textStyle);
      final tp = TextPainter(text: span, textDirection: TextDirection.ltr)
        ..layout();
      tp.paint(canvas, Offset(leftMargin - tp.width - 6, y - tp.height / 2));
    }

    final points = switch (period) {
      'Week' => const [
        Offset(0.0, 0.2),
        Offset(0.2, 0.45),
        Offset(0.4, 0.35),
        Offset(0.6, 0.7),
        Offset(0.8, 0.65),
        Offset(1.0, 0.85),
      ],
      'Month' => const [
        Offset(0.0, 0.15),
        Offset(0.2, 0.3),
        Offset(0.4, 0.55),
        Offset(0.6, 0.5),
        Offset(0.8, 0.8),
        Offset(1.0, 0.9),
      ],
      _ => const [
        Offset(0.0, 0.08),
        Offset(0.18, 0.38),
        Offset(0.32, 0.28),
        Offset(0.48, 0.62),
        Offset(0.62, 0.52),
        Offset(0.78, 0.72),
        Offset(0.9, 0.68),
        Offset(1.0, 0.94),
      ],
    };

    final path = Path();
    final fillPath = Path();

    final actualPoints = points.map((p) {
      return Offset(
        leftMargin + p.dx * chartWidth,
        chartHeight - (p.dy * chartHeight),
      );
    }).toList();

    path.moveTo(actualPoints.first.dx, actualPoints.first.dy);
    fillPath.moveTo(actualPoints.first.dx, actualPoints.first.dy);

    for (int i = 0; i < actualPoints.length - 1; i++) {
      final p0 = actualPoints[i];
      final p1 = actualPoints[i + 1];
      final controlX = (p0.dx + p1.dx) / 2;
      path.cubicTo(controlX, p0.dy, controlX, p1.dy, p1.dx, p1.dy);
      fillPath.cubicTo(controlX, p0.dy, controlX, p1.dy, p1.dx, p1.dy);
    }

    fillPath.lineTo(leftMargin + chartWidth, chartHeight);
    fillPath.lineTo(leftMargin, chartHeight);
    fillPath.close();

    final fillPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: light
            ? [
                LightColors.success.withValues(alpha: .24),
                LightColors.success.withValues(alpha: .12),
                LightColors.surface,
              ]
            : const [Color(0xFF1B6A4E), Color(0xFF134E3E), Color(0xFF0F362B)],
      ).createShader(Rect.fromLTWH(leftMargin, 0, chartWidth, chartHeight))
      ..style = PaintingStyle.fill;
    canvas.drawPath(fillPath, fillPaint);

    final strokePaint = Paint()
      ..color = light ? LightColors.success : const Color(0xFF22C55E)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(path, strokePaint);

    final xLabels = switch (period) {
      'Week' => ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'],
      'Month' => ['W1', 'W2', 'W3', 'W4'],
      _ => ['9am', '10am', '11am', '12pm'],
    };

    for (int i = 0; i < xLabels.length; i++) {
      final x = leftMargin + (chartWidth / (xLabels.length - 1)) * i;
      final span = TextSpan(text: xLabels[i], style: textStyle);
      final tp = TextPainter(text: span, textDirection: TextDirection.ltr)
        ..layout();
      tp.paint(canvas, Offset(x - tp.width / 2, chartHeight + 6));
    }
  }

  @override
  bool shouldRepaint(covariant _OrdersChartPainter oldDelegate) =>
      oldDelegate.period != period || oldDelegate.light != light;
}

class _Action extends StatelessWidget {
  const _Action(this.label, this.icon, this.destination);
  final String label;
  final IconData icon;
  final Widget destination;

  @override
  Widget build(BuildContext context) => AdminPanel(
    onTap: () => Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => destination)),
    child: Row(
      children: [
        Icon(
          icon,
          color: MenuPalette.gold.inTheme(context, LightColors.goldText),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: AppText(
            label,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
        ),
        const Icon(Icons.arrow_forward, size: 18),
      ],
    ),
  );
}

class _OrderSection extends StatelessWidget {
  const _OrderSection({
    required this.title,
    required this.orders,
    required this.empty,
    this.compact = false,
    required this.destination,
  });
  final Widget destination;
  final String title;
  final Iterable<OrderModel> orders;
  final String empty;
  final bool compact;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      AdminSectionTitle(title),
      if (orders.isEmpty) AdminPanel(child: AdminMessage(message: empty)),
      for (final order in orders.take(2))
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: AdminOrderCard(order: order, compact: compact),
        ),
      if (orders.isNotEmpty)
        Align(
          alignment: Alignment.centerRight,
          child: TextButton.icon(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => destination),
            ),
            icon: const Icon(Icons.arrow_forward, size: 16),
            label: AppText(compact ? 'View more kitchen orders' : 'View more orders'),
          ),
        ),
    ],
  );
}


class _AnalyticsChartSeries {
  const _AnalyticsChartSeries({
    required this.label,
    required this.color,
    required this.values,
  });

  final String label;
  final Color color;
  final List<double> values;
}

class _AnalyticsChart extends StatelessWidget {
  const _AnalyticsChart({
    required this.title,
    required this.subtitle,
    required this.labels,
    required this.series,
    this.lineChart = false,
    this.valuePrefix = '',
  });

  final String title;
  final String subtitle;
  final List<String> labels;
  final List<_AnalyticsChartSeries> series;
  final bool lineChart;
  final String valuePrefix;

  @override
  Widget build(BuildContext context) {
    final foreground = Colors.white.inTheme(context, LightColors.text);
    final muted = const Color(0xFF8295A7).inTheme(context, LightColors.secondaryText);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFF101B24).inTheme(context, LightColors.background),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFF344653).inTheme(context, LightColors.border)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title, style: TextStyle(color: foreground, fontSize: 13, fontWeight: FontWeight.w800)),
        const SizedBox(height: 3),
        Text(subtitle, style: TextStyle(color: muted, fontSize: 10)),
        const SizedBox(height: 14),
        SizedBox(
          height: 178,
          width: double.infinity,
          child: CustomPaint(
            painter: _AnalyticsChartPainter(
              labels: labels,
              series: series,
              lineChart: lineChart,
              textColor: muted,
              gridColor: const Color(0xFF344653).inTheme(context, LightColors.border),
              valuePrefix: valuePrefix,
            ),
          ),
        ),
        if (series.length > 1) ...[
          const SizedBox(height: 10),
          Wrap(spacing: 12, runSpacing: 7, children: [
            for (final item in series)
              Row(mainAxisSize: MainAxisSize.min, children: [
                Container(width: 7, height: 7, decoration: BoxDecoration(color: item.color, shape: BoxShape.circle)),
                const SizedBox(width: 5),
                Text(item.label, style: TextStyle(color: muted, fontSize: 9)),
              ]),
          ]),
        ],
      ]),
    );
  }
}

class _AnalyticsChartPainter extends CustomPainter {
  _AnalyticsChartPainter({
    required this.labels,
    required this.series,
    required this.lineChart,
    required this.textColor,
    required this.gridColor,
    required this.valuePrefix,
  });

  final List<String> labels;
  final List<_AnalyticsChartSeries> series;
  final bool lineChart;
  final Color textColor;
  final Color gridColor;
  final String valuePrefix;

  @override
  void paint(Canvas canvas, Size size) {
    const left = 42.0;
    const right = 8.0;
    const top = 8.0;
    const bottom = 27.0;
    final plot = Rect.fromLTRB(left, top, size.width - right, size.height - bottom);
    if (plot.width <= 0 || plot.height <= 0) return;
    final allValues = series.expand((item) => item.values).toList();
    final maxValue = allValues.isEmpty ? 0.0 : allValues.fold<double>(0, (a, b) => a > b ? a : b);
    final ceiling = maxValue <= 0 ? 1.0 : maxValue * 1.15;
    final gridPaint = Paint()..color = gridColor..strokeWidth = 0.7;
    final labelStyle = TextStyle(color: textColor, fontSize: 8);
    for (var i = 0; i <= 3; i++) {
      final y = plot.bottom - (plot.height * i / 3);
      canvas.drawLine(Offset(plot.left, y), Offset(plot.right, y), gridPaint);
      final value = maxValue * i / 3;
      final text = TextPainter(
        text: TextSpan(text: valuePrefix + (value >= 1000 ? value.toStringAsFixed(0) : value.toStringAsFixed(value % 1 == 0 ? 0 : 1)), style: labelStyle),
        textDirection: TextDirection.ltr,
        maxLines: 1,
      )..layout(maxWidth: left - 5);
      text.paint(canvas, Offset(0, y - text.height / 2));
    }
    final count = labels.length;
    if (count == 0) return;
    final stepX = count == 1 ? 0.0 : plot.width / (count - 1);
    final labelEvery = count <= 7 ? 1 : (count / 6).ceil();
    for (var i = 0; i < count; i++) {
      if (i % labelEvery != 0 && i != count - 1) continue;
      final tp = TextPainter(
        text: TextSpan(text: labels[i], style: labelStyle),
        textDirection: TextDirection.ltr,
      )..layout();
      final x = count == 1 ? plot.center.dx : plot.left + i * stepX;
      tp.paint(canvas, Offset((x - tp.width / 2).clamp(plot.left, plot.right - tp.width).toDouble(), plot.bottom + 7));
    }
    if (lineChart) {
      for (final item in series) {
        final points = <Offset>[];
        for (var i = 0; i < item.values.length && i < count; i++) {
          final x = count == 1 ? plot.center.dx : plot.left + i * stepX;
          final y = plot.bottom - (item.values[i] / ceiling) * plot.height;
          points.add(Offset(x, y));
        }
        if (points.length > 1) {
          final path = Path()..moveTo(points.first.dx, points.first.dy);
          for (final point in points.skip(1)) { path.lineTo(point.dx, point.dy); }
          canvas.drawPath(path, Paint()..color = item.color..strokeWidth = 2.5..style = PaintingStyle.stroke..strokeCap = StrokeCap.round..strokeJoin = StrokeJoin.round);
        }
        for (final point in points) {
          canvas.drawCircle(point, 3, Paint()..color = item.color);
          canvas.drawCircle(point, 1.3, Paint()..color = const Color(0xFF101B24));
        }
      }
    } else {
      final groupWidth = plot.width / count;
      final available = groupWidth * .72;
      final barWidth = (available / series.length).clamp(2.0, 18.0).toDouble();
      for (var i = 0; i < count; i++) {
        final centerX = plot.left + groupWidth * (i + .5);
        for (var j = 0; j < series.length; j++) {
          if (i >= series[j].values.length) continue;
          final value = series[j].values[i];
          final height = (value / ceiling) * plot.height;
          final x = centerX - (series.length * barWidth) / 2 + j * barWidth;
          final rect = RRect.fromRectAndRadius(
            Rect.fromLTWH(x, plot.bottom - height, barWidth - 1, height),
            const Radius.circular(3),
          );
          canvas.drawRRect(rect, Paint()..color = series[j].color);
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant _AnalyticsChartPainter oldDelegate) =>
      oldDelegate.labels != labels || oldDelegate.series != series ||
      oldDelegate.lineChart != lineChart || oldDelegate.gridColor != gridColor;
}


class AdminFeedbackDetailsScreen extends StatelessWidget {
  const AdminFeedbackDetailsScreen({super.key, required this.data, required this.documentId});

  final Map<String, dynamic> data;
  final String documentId;

  @override
  Widget build(BuildContext context) {
    final orderId = (data['orderId'] ?? documentId).toString();
    return FutureBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      future: FirebaseEnvironment.store.collection('orders').doc(orderId).get(),
      builder: (context, snapshot) {
        final order = snapshot.data?.data() ?? const <String, dynamic>{};
        final merged = Map<String, dynamic>.from(data);
        merged['tableNo'] ??= order['table_no'] ?? order['tableNo'];
        merged['customerName'] ??= order['customerName'] ?? order['customer_name'] ?? order['client_name'];
        final savedMeals = (merged['mealRatings'] as List?) ?? const [];
        final orderMeals = (order['meals'] as List?)?.whereType<Map>().toList() ?? const [];
        merged['mealRatings'] = savedMeals.map((entry) {
          if (entry is! Map) return entry;
          final item = Map<String, dynamic>.from(entry);
          final id = (item['mealId'] ?? item['meal_id'] ?? '').toString();
          final matching = orderMeals.where((meal) =>
            (meal['meal_id'] ?? meal['mealId'] ?? meal['id'])?.toString() == id
          ).firstOrNull;
          item['mealName'] ??= matching?['meal_name'] ?? matching?['mealName'] ?? matching?['name'];
          item['mealImage'] ??= matching?['meal_image'] ?? matching?['mealImage'] ?? matching?['imageUrl'] ?? matching?['image_url'];
          return item;
        }).toList();
        return _buildDetails(context, merged);
      },
    );
  }

  Widget _buildDetails(BuildContext context, Map<String, dynamic> data) {
    final meals = (data['mealRatings'] as List?) ?? const [];
    final rating = (data['overallRating'] as num?)?.toDouble() ?? 0;
    final notes = (data['notes'] as String?)?.trim() ?? '';
    final table = data['tableNo'] ?? data['table_no'];
    final customer = data['customerName'] ?? data['customerId'] ?? 'Not available';
    final created = data['createdAt'] ?? data['created_at'];
    final date = created is Timestamp ? created.toDate() : null;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final background = dark ? const Color(0xFF0B1219) : const Color(0xFFF4F7FA);
    final panel = dark ? const Color(0xFF151F2A) : Colors.white;
    final primaryText = dark ? Colors.white : const Color(0xFF17212B);
    final muted = dark ? const Color(0xFF9AABBA) : const Color(0xFF718096);
    final gold = const Color(0xFFFFC45C);

    return Scaffold(
      backgroundColor: background,
      appBar: AppBar(backgroundColor: background, elevation: 0,
        title: const Text('Customer Feedback')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 8, 18, 28),
          children: [
            Container(
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                gradient: const LinearGradient(colors: [Color(0xFF1C3445), Color(0xFF17232F)],
                  begin: Alignment.topLeft, end: Alignment.bottomRight),
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: Colors.white.withValues(alpha: .07)),
              ),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Container(width: 44, height: 44,
                    decoration: BoxDecoration(color: gold.withValues(alpha: .16),
                      borderRadius: BorderRadius.circular(14)),
                    child: Icon(Icons.rate_review_rounded, color: gold, size: 23)),
                  const SizedBox(width: 12),
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const Text('Order feedback', style: TextStyle(color: Colors.white70, fontSize: 12)),
                    const SizedBox(height: 3),
                    Text('Order #${data['orderId'] ?? documentId}', maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w800)),
                  ])),
                ]),
                const SizedBox(height: 22),
                Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  Text(rating > 0 ? rating.toStringAsFixed(1) : '—',
                    style: const TextStyle(color: Colors.white, fontSize: 42, height: 1, fontWeight: FontWeight.w800)),
                  const Padding(padding: EdgeInsets.only(bottom: 5, left: 5),
                    child: Text('/ 5', style: TextStyle(color: Colors.white60, fontSize: 15))),
                  const Spacer(),
                  Row(children: List.generate(5, (i) => Icon(
                    i < rating.round() ? Icons.star_rounded : Icons.star_outline_rounded,
                    color: gold, size: 23))),
                ]),
                const SizedBox(height: 8),
                const Text('Overall customer rating', style: TextStyle(color: Colors.white60, fontSize: 12)),
              ]),
            ),
            const SizedBox(height: 16),
            _feedbackPanel(context, panel, primaryText, muted,
              title: 'Customer details', icon: Icons.person_outline_rounded,
              child: Column(children: [
                _feedbackInfoRow(Icons.person_outline, 'Customer', '$customer', primaryText, muted),
                const SizedBox(height: 13),
                _feedbackInfoRow(Icons.table_restaurant_outlined, 'Table',
                  table == null ? 'Not available' : 'Table $table', primaryText, muted),
                const SizedBox(height: 13),
                _feedbackInfoRow(Icons.schedule_rounded, 'Submitted',
                  date == null ? 'Not available' : _formatFeedbackDate(date), primaryText, muted),
              ])),
            const SizedBox(height: 14),
            _feedbackPanel(context, panel, primaryText, muted,
              title: 'Meal ratings', icon: Icons.restaurant_menu_rounded,
              child: meals.isEmpty
                ? Text('No individual meal ratings were submitted.', style: TextStyle(color: muted, fontSize: 13))
                : Column(children: [
                    for (var i = 0; i < meals.length; i++)
                      if (meals[i] is Map) ...[
                        if (i > 0) Divider(height: 20, color: muted.withValues(alpha: .18)),
                        _feedbackMealRow(context, Map<String, dynamic>.from(meals[i] as Map),
                          primaryText, muted, gold),
                      ],
                  ])),
            const SizedBox(height: 14),
            _feedbackPanel(context, panel, primaryText, muted,
              title: 'Customer comment', icon: Icons.chat_bubble_outline_rounded,
              child: notes.isEmpty
                ? Text('No written comment was added.', style: TextStyle(color: muted, fontSize: 13))
                : Text(notes, style: TextStyle(color: primaryText, height: 1.55, fontSize: 14))),
          ],
        ),
      ),
    );
  }

  Widget _feedbackMealRow(BuildContext context, Map<String, dynamic> meal,
      Color textColor, Color muted, Color gold) {
    final name = (meal['mealName'] ?? meal['name'] ?? 'Meal').toString();
    final image = (meal['mealImage'] ?? meal['meal_image'] ?? meal['imageUrl'] ?? '').toString();
    final mealRating = meal['rating'] ?? '—';
    return Row(children: [
      ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: Container(
          width: 66, height: 66, color: const Color(0xFF0B1A22),
          child: image.trim().isEmpty
            ? Icon(Icons.restaurant, color: muted, size: 27)
            : Image.network(image, fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => Icon(Icons.restaurant, color: muted, size: 27)),
        ),
      ),
      const SizedBox(width: 13),
      Expanded(child: Text(name, maxLines: 2, overflow: TextOverflow.ellipsis,
        style: TextStyle(color: textColor, fontWeight: FontWeight.w700, fontSize: 14))),
      const SizedBox(width: 8),
      Icon(Icons.star_rounded, color: gold, size: 17),
      const SizedBox(width: 3),
      Text('$mealRating/5', style: TextStyle(color: textColor, fontWeight: FontWeight.w700)),
    ]);
  }

  Widget _feedbackPanel(BuildContext context, Color panel, Color textColor, Color muted,
      {required String title, required IconData icon, required Widget child}) {
    return Container(
      padding: const EdgeInsets.all(17),
      decoration: BoxDecoration(color: panel, borderRadius: BorderRadius.circular(18),
          border: Border.all(color: muted.withValues(alpha: .14))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [Icon(icon, color: Theme.of(context).colorScheme.primary, size: 19),
          const SizedBox(width: 9), Text(title, style: TextStyle(color: textColor,
              fontWeight: FontWeight.w800, fontSize: 14))]),
        const SizedBox(height: 16),
        child,
      ]),
    );
  }

  Widget _feedbackInfoRow(IconData icon, String label, String value, Color text, Color muted) => Row(children: [
    Icon(icon, size: 17, color: muted), const SizedBox(width: 10),
    Expanded(child: Text(label, style: TextStyle(color: muted, fontSize: 12))),
    Flexible(child: Text(value, textAlign: TextAlign.end, maxLines: 2,
        overflow: TextOverflow.ellipsis, style: TextStyle(color: text, fontSize: 12, fontWeight: FontWeight.w600))),
  ]);

  String _formatFeedbackDate(DateTime value) {
    final local = value.toLocal();
    final d = local.day.toString().padLeft(2, '0');
    final m = local.month.toString().padLeft(2, '0');
    final h = local.hour.toString().padLeft(2, '0');
    final min = local.minute.toString().padLeft(2, '0');
    return '$d/$m/${local.year} · $h:$min';
  }
}
