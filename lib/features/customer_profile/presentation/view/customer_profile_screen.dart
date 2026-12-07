import 'package:flutter/material.dart';
import 'package:goodfood_ecosystem/features/chef_bot/chef_bot_overlay.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:goodfood_ecosystem/core/localization/app_locale_cubit.dart';
import 'package:goodfood_ecosystem/core/localization/goodfood_localizations.dart';
import 'package:goodfood_ecosystem/core/session/table_session_service.dart';
import 'package:goodfood_ecosystem/core/theme/light_colors.dart';
import 'package:goodfood_ecosystem/core/theme/theme_cubit.dart';
import 'package:goodfood_ecosystem/core/widgets/app_bottom_navigation_bar.dart';
import 'package:goodfood_ecosystem/core/widgets/app_snack_bar.dart';
import 'package:goodfood_ecosystem/features/customer_order_management/presentation/view/customer_details_view.dart';
import 'package:goodfood_ecosystem/features/customer_order_management/presentation/view_model/customer_order_cubit.dart';
import 'package:goodfood_ecosystem/features/menu/presentation/widgets/menu_palette.dart';

/// Opens the customer Profile page.
///
/// From the Menu use the default push. From the Orders page pass
/// `replace: true` so the stack stays `[menu, one-of(orders|profile)]`.
Future<void> openCustomerProfile(BuildContext context, {bool replace = false}) {
  final customerCubit = context.read<CustomerOrderCubit?>();
  final route = MaterialPageRoute<void>(
    settings: const RouteSettings(name: '/customer_profile'),
    builder: (_) => CustomerProfileScreen(customerCubit: customerCubit),
  );
  final navigator = Navigator.of(context);
  return replace ? navigator.pushReplacement(route) : navigator.push(route);
}

/// Shows the live table session, the customer's details and app settings.
/// Session state is bound to [TableSessionService.sessionInfo], which mirrors
/// Firestore in real time, so it can never show a stale "Active".
class CustomerProfileScreen extends StatelessWidget {
  const CustomerProfileScreen({super.key, this.customerCubit});

  /// Present when opened from the Menu; enables "Edit details".
  final CustomerOrderCubit? customerCubit;

  static const _wideBreakpoint = 800.0;

  void _navigate(BuildContext context, int index) {
    switch (index) {
      case 1:
        Navigator.of(context).maybePop();
      case 2:
        Navigator.of(
          context,
        ).pushReplacementNamed('/orders', arguments: const <String>[]);
    }
  }

  void _editDetails(BuildContext context) {
    final cubit = customerCubit;
    if (cubit == null) return;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        settings: const ChefBotCustomerRoute(),
        builder: (_) => BlocProvider.value(
          value: cubit,
          child: const CustomerDetailsView(editMode: true),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= _wideBreakpoint;
    final background = MenuPalette.bg.inTheme(context, LightColors.background);
    final surface = MenuPalette.surface.inTheme(context, LightColors.surface);
    final gold = MenuPalette.gold.inTheme(context, LightColors.goldText);
    final muted = MenuPalette.muted.inTheme(context, LightColors.secondaryText);

    const items = [
      AppNavigationItem(label: 'Profile', icon: Icons.person_outline),
      AppNavigationItem(label: 'Menu', icon: Icons.restaurant_menu_outlined),
      AppNavigationItem(label: 'Orders', icon: Icons.receipt_long_outlined),
    ];

    final content = Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 720),
        child: ValueListenableBuilder<TableSessionInfo>(
          valueListenable: TableSessionService.instance.sessionInfo,
          builder: (context, info, _) => ListView(
            padding: EdgeInsets.fromLTRB(wide ? 28 : 16, 20, wide ? 28 : 16, 28),
            children: [
              AppText(
                'Profile',
                style: TextStyle(
                  color: Colors.white.inTheme(context, LightColors.text),
                  fontSize: 26,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 18),
              _ProfileHeader(info: info, customerCubit: customerCubit),
              const SizedBox(height: 16),
              _SectionCard(
                title: 'Session Information',
                icon: Icons.table_restaurant_outlined,
                children: [
                  _InfoRow(
                    label: 'Table Number',
                    value: _tableText(info, customerCubit),
                  ),
                  _InfoRow(
                    label: 'Session Status',
                    trailing: _StatusChip(status: info.status),
                  ),
                  _InfoRow(
                    label: 'Session ID',
                    value: _shortId(info.sessionId),
                  ),
                  _InfoRow(
                    label: 'Started',
                    value: _formatDateTime(info.startedAt),
                  ),
                  _InfoRow(
                    label: 'Last activity',
                    value: _formatDateTime(info.lastActivityAt),
                    last: true,
                  ),
                ],
              ),
              const SizedBox(height: 16),
              _SectionCard(
                title: 'Customer Information',
                icon: Icons.person_outline,
                action: (customerCubit != null && info.isActive)
                    ? TextButton.icon(
                        onPressed: () => _editDetails(context),
                        icon: Icon(Icons.edit_outlined, size: 16, color: gold),
                        label: AppText(
                          'Edit details',
                          style: TextStyle(
                            color: gold,
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                          ),
                        ),
                      )
                    : null,
                children: _customerRows(context, info),
              ),
              const SizedBox(height: 16),
              const _SettingsCard(),
            ],
          ),
        ),
      ),
    );

    return Scaffold(
      backgroundColor: background,
      body: SafeArea(
        child: Row(
          textDirection: Directionality.of(context),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (wide)
              AppNavigationRail(
                items: items,
                selectedIndex: 0,
                onDestinationSelected: (index) => _navigate(context, index),
                backgroundColor: background,
                indicatorColor: surface,
                selectedColor: gold,
                unselectedColor: muted,
                width: 260,
              ),
            Expanded(child: content),
          ],
        ),
      ),
      bottomNavigationBar: wide
          ? null
          : AppBottomNavigationBar(
              items: items,
              selectedIndex: 0,
              onDestinationSelected: (index) => _navigate(context, index),
              backgroundColor: background,
              indicatorColor: surface,
              selectedColor: gold,
              unselectedColor: muted,
            ),
    );
  }

  List<Widget> _customerRows(BuildContext context, TableSessionInfo info) {
    final name = (info.customerName ?? customerCubit?.name)?.trim();
    final guests = info.guests ?? customerCubit?.noOfGuests;
    final hasName = name != null && name.isNotEmpty;
    if (!hasName && guests == null) {
      return [
        AppText(
          'No customer details yet.',
          style: TextStyle(
            color: MenuPalette.muted.inTheme(
              context,
              LightColors.secondaryText,
            ),
          ),
        ),
      ];
    }
    return [
      if (hasName)
        _InfoRow(label: 'Name', value: name, last: guests == null),
      if (guests != null)
        _InfoRow(label: 'Number of Guests', value: '$guests', last: true),
    ];
  }

  static String? _tableText(TableSessionInfo info, CustomerOrderCubit? cubit) {
    final table = info.tableNo ?? cubit?.tableNo;
    return table?.toString();
  }

  static String? _shortId(String? id) {
    if (id == null || id.isEmpty) return null;
    return '#${(id.length > 8 ? id.substring(0, 8) : id).toUpperCase()}';
  }

  static String? _formatDateTime(DateTime? value) {
    if (value == null) return null;
    final d = value.toLocal();
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(d.day)}/${two(d.month)}/${d.year}  ${two(d.hour)}:${two(d.minute)}';
  }
}

class _ProfileHeader extends StatelessWidget {
  const _ProfileHeader({required this.info, required this.customerCubit});

  final TableSessionInfo info;
  final CustomerOrderCubit? customerCubit;

  @override
  Widget build(BuildContext context) {
    final name = (info.customerName ?? customerCubit?.name)?.trim();
    final hasName = name != null && name.isNotEmpty;
    final table = info.tableNo ?? customerCubit?.tableNo;
    final gold = MenuPalette.gold.inTheme(context, LightColors.gold);
    final textColor = Colors.white.inTheme(context, LightColors.text);
    final muted = MenuPalette.muted.inTheme(context, LightColors.secondaryText);

    return _Card(
      child: Row(
        children: [
          Container(
            width: 64,
            height: 64,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: gold.withValues(alpha: .16),
              border: Border.all(color: gold, width: 1.5),
            ),
            child: hasName
                ? Text(
                    name!.characters.first.toUpperCase(),
                    style: TextStyle(
                      color: MenuPalette.gold.inTheme(
                        context,
                        LightColors.goldText,
                      ),
                      fontSize: 26,
                      fontWeight: FontWeight.w800,
                    ),
                  )
                : Icon(
                    Icons.person_outline,
                    size: 32,
                    color: MenuPalette.gold.inTheme(
                      context,
                      LightColors.goldText,
                    ),
                  ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                hasName
                    ? Text(
                        name!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: textColor,
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                        ),
                      )
                    : AppText(
                        'Guest',
                        style: TextStyle(
                          color: textColor,
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                const SizedBox(height: 4),
                if (table != null)
                  AppText(
                    'Table $table',
                    style: TextStyle(color: muted, fontSize: 14),
                  ),
                const SizedBox(height: 10),
                _StatusChip(status: info.status),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.status});

  final TableSessionStatus status;

  @override
  Widget build(BuildContext context) {
    final active = status == TableSessionStatus.active;
    final idle = status == TableSessionStatus.idle;
    final color = idle
        ? const Color(0xFFE6A23C)
        : active
            ? MenuPalette.success.inTheme(context, LightColors.success)
            : const Color(0xFFE5645C).inTheme(context, LightColors.error);
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .14),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: .5)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 7),
          AppText(
            active ? 'Active' : idle ? 'Idle' : 'Inactive',
            style: TextStyle(
              color: color,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _SettingsCard extends StatelessWidget {
  const _SettingsCard();

  @override
  Widget build(BuildContext context) {
    final theme = context.watch<ThemeCubit?>();
    final locale = context.watch<AppLocaleCubit?>();
    final muted = MenuPalette.muted.inTheme(context, LightColors.secondaryText);

    Future<void> run(
      Future<void> Function() action,
      String errorMessage,
    ) async {
      try {
        await action();
      } catch (_) {
        if (!context.mounted) return;
        showAppSnackBar(
          context,
          message: errorMessage,
          kind: FeedbackKind.error,
        );
      }
    }

    return _SectionCard(
      title: 'Settings',
      icon: Icons.settings_outlined,
      children: [
        if (theme != null) ...[
          AppText(
            'Switch Mode',
            style: TextStyle(
              color: Colors.white.inTheme(context, LightColors.text),
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 10),
          _Segmented(
            selectedIndex: theme.state == ThemeMode.light ? 1 : 0,
            options: const [
              _SegmentOption(label: 'Dark mode', icon: Icons.dark_mode_outlined),
              _SegmentOption(
                label: 'Light mode',
                icon: Icons.light_mode_outlined,
              ),
            ],
            onChanged: (index) => run(
              () => theme.setLight(index == 1),
              'Could not save theme preference.',
            ),
          ),
        ],
        if (theme != null && locale != null)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Divider(
              height: 1,
              color: MenuPalette.border.inTheme(context, LightColors.border),
            ),
          ),
        if (locale != null) ...[
          AppText(
            'Language',
            style: TextStyle(
              color: Colors.white.inTheme(context, LightColors.text),
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 4),
          AppText(
            'Choose your preferred language',
            style: TextStyle(color: muted, fontSize: 12.5),
          ),
          const SizedBox(height: 10),
          _Segmented(
            selectedIndex: locale.state.languageCode == 'ar' ? 0 : 1,
            options: const [
              // Language names stay in their own language on purpose.
              _SegmentOption(
                label: 'العربية',
                icon: Icons.translate,
                translate: false,
              ),
              _SegmentOption(
                label: 'English',
                icon: Icons.language,
                translate: false,
              ),
            ],
            onChanged: (index) => run(
              () => locale.select(index == 0 ? 'ar' : 'en'),
              'Could not save language. Please try again.',
            ),
          ),
        ],
      ],
    );
  }
}

class _SegmentOption {
  const _SegmentOption({
    required this.label,
    required this.icon,
    this.translate = true,
  });

  final String label;
  final IconData icon;
  final bool translate;
}

class _Segmented extends StatelessWidget {
  const _Segmented({
    required this.options,
    required this.selectedIndex,
    required this.onChanged,
  });

  final List<_SegmentOption> options;
  final int selectedIndex;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final border = MenuPalette.border.inTheme(context, LightColors.border);
    final gold = MenuPalette.gold.inTheme(context, LightColors.gold);
    final onGold = Colors.black.inTheme(context, LightColors.onGold);
    final muted = MenuPalette.muted.inTheme(context, LightColors.secondaryText);

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: border),
        color: MenuPalette.bg
            .inTheme(context, LightColors.secondarySurface)
            .withValues(alpha: .6),
      ),
      child: Row(
        children: [
          for (var i = 0; i < options.length; i++)
            Expanded(
              child: Semantics(
                button: true,
                selected: i == selectedIndex,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: i == selectedIndex ? null : () => onChanged(i),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    height: 44,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: i == selectedIndex ? gold : Colors.transparent,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          options[i].icon,
                          size: 18,
                          color: i == selectedIndex ? onGold : muted,
                        ),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            options[i].translate
                                ? context.tr(options[i].label)
                                : options[i].label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: i == selectedIndex ? onGold : muted,
                              fontWeight: FontWeight.w700,
                              fontSize: 14,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: MenuPalette.surface.inTheme(context, LightColors.surface),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: MenuPalette.border.inTheme(context, LightColors.border),
        ),
      ),
      child: child,
    );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({
    required this.title,
    required this.icon,
    required this.children,
    this.action,
  });

  final String title;
  final IconData icon;
  final List<Widget> children;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return _Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                icon,
                size: 20,
                color: MenuPalette.gold.inTheme(context, LightColors.goldText),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: AppText(
                  title,
                  style: TextStyle(
                    color: Colors.white.inTheme(context, LightColors.text),
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              if (action != null) action!,
            ],
          ),
          const SizedBox(height: 14),
          ...children,
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.label,
    this.value,
    this.trailing,
    this.last = false,
  });

  final String label;
  final String? value;
  final Widget? trailing;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final muted = MenuPalette.muted.inTheme(context, LightColors.secondaryText);
    final unavailable = value == null && trailing == null;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 11),
          child: Row(
            children: [
              Expanded(
                flex: 4,
                child: AppText(
                  label,
                  style: TextStyle(color: muted, fontSize: 14),
                ),
              ),
              Expanded(
                flex: 5,
                child: Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child:
                      trailing ??
                      Text(
                        unavailable ? context.tr('Not available') : value!,
                        textAlign: TextAlign.end,
                        style: TextStyle(
                          color: unavailable
                              ? muted
                              : Colors.white.inTheme(
                                  context,
                                  LightColors.text,
                                ),
                          fontSize: 14.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                ),
              ),
            ],
          ),
        ),
        if (!last)
          Divider(
            height: 1,
            color: MenuPalette.border.inTheme(context, LightColors.border),
          ),
      ],
    );
  }
}
