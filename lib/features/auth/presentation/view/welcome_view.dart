import 'package:goodfood_ecosystem/core/theme/light_colors.dart';
import 'package:goodfood_ecosystem/core/localization/goodfood_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:goodfood_ecosystem/core/constants/app_assets.dart';
import 'package:goodfood_ecosystem/core/constants/app_colors.dart';
import 'package:goodfood_ecosystem/core/constants/app_fonts.dart';
import 'package:goodfood_ecosystem/core/session/customer_session_service.dart';
import 'package:goodfood_ecosystem/core/session/table_session_service.dart';
import 'package:goodfood_ecosystem/core/session/tablet_device_service.dart';
import 'package:goodfood_ecosystem/core/firebase/firebase_environment.dart';
import 'package:goodfood_ecosystem/features/auth/presentation/view/device_setup_screen.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:goodfood_ecosystem/features/customer_order_management/data/models/order_item_model.dart';

class WelcomeView extends StatefulWidget {
  const WelcomeView({super.key});

  @override
  State<WelcomeView> createState() => _WelcomeViewState();
}

class _WelcomeViewState extends State<WelcomeView> {
  bool _isStarting = false;

  Future<void> _startOrdering(BuildContext context) async {
    if (_isStarting) return;

    setState(() => _isStarting = true);
    try {
      if (FirebaseEnvironment.useOwnedCustomerOrders) {
        final auth = FirebaseEnvironment.auth;
        if (auth.currentUser?.isAnonymous != true) {
          if (auth.currentUser != null) await auth.signOut();
          await auth.signInAnonymously();
        }
      } else if (FirebaseEnvironment.auth.currentUser == null) {
        await FirebaseEnvironment.auth.signInAnonymously();
      }

      final assignment =
          await TabletDeviceService.instance.currentAssignment();
      if (assignment == null) {
        final configured = await Navigator.of(context).push<bool>(
          MaterialPageRoute<bool>(
            builder: (_) => const DeviceSetupScreen(),
          ),
        );
        if (configured != true || !context.mounted) return;
      }

      // If the previous customer returned to Welcome manually, close that
      // Firestore session before creating the next one.
      await TableSessionService.instance.endSession(
        reason: 'new_customer_started',
        returnToWelcome: false,
      );
      await CustomerSessionService.startNewSession();
      // In owned-order mode, rotate anonymous Firebase identity too;
      // otherwise Firebase would restore the previous tablet guest.
      if (FirebaseEnvironment.useOwnedCustomerOrders) {
        await FirebaseEnvironment.auth.signOut();
        await FirebaseEnvironment.auth.signInAnonymously();
      }
      final cartBoxName = FirebaseEnvironment.useEmulators
          ? 'cartBox_chef_emulator'
          : 'cartBox';
      if (Hive.isBoxOpen(cartBoxName)) {
        await Hive.box<OrderItemModel>(cartBoxName).clear();
      }
      if (context.mounted) {
        Navigator.pushNamed(context, '/customer_details');
      }
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Could not start a new customer session. Please try again.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isStarting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        automaticallyImplyLeading: false,
        
      ),
      body: DecoratedBox(
        decoration: BoxDecoration(
          image: DecorationImage(
            colorFilter: context.lightPhotoTint,
            image: AssetImage('${AppAssets.path}welcome_background.png'),
            fit: BoxFit.cover,
            alignment: Alignment.center,
          ),
        ),
        child: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final wide = constraints.maxWidth >= 800;
              final scale = (constraints.maxWidth / 900)
                  .clamp(1.0, 1.45)
                  .toDouble();
              final content = Container(
                constraints: const BoxConstraints(maxWidth: 1120),
                margin: EdgeInsets.symmetric(
                  horizontal: wide ? 36 : 20,
                  vertical: wide ? 28 : 16,
                ),
                padding: EdgeInsets.all(wide ? 44 : 24),
                decoration: BoxDecoration(
                  color: const Color(
                    0xD9001014,
                  ).inTheme(context, LightColors.background),
                  borderRadius: BorderRadius.circular(wide ? 32 : 24),
                  border: Border.all(
                    color: AppColors.cardBorder
                        .inTheme(context, LightColors.border)
                        .withOpacity(.7),
                  ),
                  boxShadow: const [
                    BoxShadow(
                      color: Colors.black38,
                      blurRadius: 30,
                      offset: Offset(0, 14),
                    ),
                  ],
                ),
                child: wide
                    ? Row(
                        children: [
                          Expanded(child: _brandPanel(context, scale)),
                          SizedBox(width: 52 * scale),
                          Expanded(
                            child: _welcomeActions(
                              context,
                              scale,
                              centered: false,
                            ),
                          ),
                        ],
                      )
                    : Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _brandPanel(context, scale),
                          SizedBox(height: 36 * scale),
                          _welcomeActions(context, scale, centered: true),
                        ],
                      ),
              );

              return Center(child: SingleChildScrollView(child: content));
            },
          ),
        ),
      ),
    );
  }

  Widget _brandPanel(BuildContext context, double scale) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SvgPicture.asset(
          '${AppAssets.path}logo.svg',
          fit: BoxFit.contain,
          width: 190 * scale,
          height: 140 * scale,
        ),
        AppText(
          'GoodFood',
          style: AppFonts.mainTitle
              .inTheme(context, LightColors.text)
              .copyWith(fontSize: 42 * scale),
        ),
        AppText(
          'RESTAURANT',
          style: AppFonts.smallGoldTiltle
              .inTheme(context, LightColors.goldText)
              .copyWith(fontSize: 14 * scale, letterSpacing: 3),
        ),
        SizedBox(height: 20 * scale),
        Container(
          width: 76 * scale,
          height: 3,
          decoration: BoxDecoration(
            color: AppColors.goldenYellow.inTheme(
              context,
              LightColors.goldText,
            ),
            borderRadius: BorderRadius.circular(8),
          ),
        ),
        SizedBox(height: 18 * scale),
        AppText(
          'Fresh ingredients  •  Great taste',
          textAlign: TextAlign.center,
          style: AppFonts.subTitle
              .inTheme(context, LightColors.secondaryText)
              .copyWith(
                fontSize: 17 * scale,
                color: Colors.white70.inTheme(
                  context,
                  LightColors.secondaryText,
                ),
              ),
        ),
      ],
    );
  }

  Widget _welcomeActions(
    BuildContext context,
    double scale, {
    required bool centered,
  }) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: centered
          ? CrossAxisAlignment.center
          : CrossAxisAlignment.start,
      children: [
        AppText(
          'Welcome',
          textAlign: centered ? TextAlign.center : TextAlign.start,
          style: AppFonts.mainTitle
              .inTheme(context, LightColors.text)
              .copyWith(fontSize: 42 * scale, height: 1.1),
        ),
        SizedBox(height: 12 * scale),
        AppText(
          'Good food, Better moments',
          textAlign: centered ? TextAlign.center : TextAlign.start,
          style: AppFonts.subTitle
              .inTheme(context, LightColors.secondaryText)
              .copyWith(fontSize: 20 * scale),
        ),
        SizedBox(height: 34 * scale),
        SizedBox(
          width: centered ? double.infinity : 360 * scale,
          height: 64 * scale,
          child: ElevatedButton(
            onPressed: _isStarting ? null : () => _startOrdering(context),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.goldDark.inTheme(
                context,
                LightColors.gold,
              ),
              disabledBackgroundColor: AppColors.goldDark.inTheme(
                context,
                LightColors.gold,
              ).withOpacity(.7),
              foregroundColor: Colors.black.inTheme(
                context,
                LightColors.onGold,
              ),
              elevation: 5,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AppText(
                    'Start Ordering',
                    style: AppFonts.subTitle
                        .inTheme(context, LightColors.secondaryText)
                        .copyWith(
                          color: Colors.black.inTheme(
                            context,
                            LightColors.onGold,
                          ),
                          fontWeight: FontWeight.bold,
                          fontSize: 20 * scale,
                        ),
                  ),
                  SizedBox(width: 12 * scale),
                  if (_isStarting)
                    SizedBox(
                      width: 22 * scale,
                      height: 22 * scale,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.5,
                        color: Colors.black.inTheme(
                          context,
                          LightColors.onGold,
                        ),
                      ),
                    )
                  else
                    Icon(
                      Icons.arrow_forward_rounded,
                      size: 27 * scale,
                      color: Colors.black.inTheme(context, LightColors.onGold),
                    ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}
