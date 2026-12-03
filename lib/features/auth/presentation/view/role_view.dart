import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../../../core/constants/app_assets.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_fonts.dart';
import '../../../../core/localization/goodfood_localizations.dart';
import '../../../../core/widgets/app_snack_bar.dart';
import '../view_model/auth_cubit.dart';
import '../view_model/auth_state.dart';
import '../widgets/role_container.dart';

class RoleView extends StatelessWidget {
  const RoleView({super.key});

  @override
  Widget build(BuildContext context) {
    final roleState = context.watch<AuthCubit>().state;
    const background = Color(0xFF080F13);
    const surface = Color(0xFF121D22);
    const muted = Color(0xFF9EAAA8);

    return BlocListener<AuthCubit, AuthState>(
      listener: (context, state) {
        if (state is AuthSelectRoleSuccessState) {
          showAppSnackBar(
            context,
            message: state.role == 'Stuff'
                ? 'You selected Staff mode.'
                : 'You selected Customer mode.',
            kind: FeedbackKind.success,
          );
          Navigator.pushReplacementNamed(
            context,
            state.role == 'Stuff' ? '/login' : '/welcome',
          );
        }
      },
      child: Scaffold(
        backgroundColor: background,
        body: Stack(
          children: [
            Positioned.fill(
              child: DecoratedBox(
                decoration:  BoxDecoration(
                  image: DecorationImage(
                    image: AssetImage('${AppAssets.path}welcome_background.png'),
                    fit: BoxFit.cover,
                  ),
                ),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        const Color(0xF0080F13),
                        const Color(0xD9080F13),
                        const Color(0xF0080F13),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            const Positioned(
              top: -110,
              left: -90,
              child: _GlowOrb(color: Color(0x223C9B72), size: 300),
            ),
            const Positioned(
              right: -130,
              bottom: -100,
              child: _GlowOrb(color: Color(0x22E5A93C), size: 340),
            ),
            SafeArea(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final wide = constraints.maxWidth >= 650;
                  return SingleChildScrollView(
                    padding: EdgeInsets.fromLTRB(
                      wide ? 40 : 22,
                      wide ? 34 : 24,
                      wide ? 40 : 22,
                      30,
                    ),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 850),
                        child: Column(
                          children: [
                            Container(
                              width: 82,
                              height: 82,
                              padding: const EdgeInsets.all(13),
                              decoration: BoxDecoration(
                                color: const Color(0xFF17251F),
                                borderRadius: BorderRadius.circular(26),
                                border: Border.all(
                                  color: AppColors.activeGreen.withValues(alpha: .35),
                                ),
                                boxShadow: const [
                                  BoxShadow(
                                    color: Color(0x3322C55E),
                                    blurRadius: 30,
                                    spreadRadius: 1,
                                  ),
                                ],
                              ),
                              child: SvgPicture.asset('${AppAssets.path}logo.svg'),
                            ),
                            const SizedBox(height: 13),
                            Text(
                              'GoodFood',
                              style: AppFonts.mainTitle
                                  .copyWith(
                                    color: Colors.white,
                                    fontSize: 30,
                                    fontWeight: FontWeight.w800,
                                  ),
                            ),
                            const SizedBox(height: 5),
                            Text(
                              'RESTAURANT',
                              style: AppFonts.smallGoldTiltle.copyWith(
                                color: AppColors.primaryGold,
                                letterSpacing: 3.2,
                              ),
                            ),
                            SizedBox(height: wide ? 42 : 34),
                            Text(
                              context.tr('Select Your Role'),
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 29,
                                height: 1.2,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -.5,
                              ),
                            ),
                            const SizedBox(height: 10),
                            Text(
                              context.tr('Choose how you want to use the app'),
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: muted,
                                fontSize: 15,
                                height: 1.5,
                              ),
                            ),
                            if (roleState is AuthSelectRoleFailState) ...[
                              const SizedBox(height: 18),
                              AppInlineFeedback(roleState.msg),
                            ],
                            SizedBox(height: wide ? 38 : 30),
                            if (wide)
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children:  [
                                  Expanded(
                                    child: RoleContainer(
                                      path: '${AppAssets.path}customer_role_illustration.png',
                                      desc: 'Browse menu, place orders and enjoy great food',
                                      type: 'Customer',
                                    ),
                                  ),
                                  SizedBox(width: 18),
                                  Expanded(
                                    child: RoleContainer(
                                      path: '${AppAssets.path}staff_role_illustration.png',
                                      desc: 'Manage orders and handle kitchen operations',
                                      type: 'Stuff',
                                    ),
                                  ),
                                ],
                              )
                            else
                               Column(
                                children: [
                                  RoleContainer(
                                    path: '${AppAssets.path}customer_role_illustration.png',
                                    desc: 'Browse menu, place orders and enjoy great food',
                                    type: 'Customer',
                                  ),
                                  SizedBox(height: 16),
                                  RoleContainer(
                                    path: '${AppAssets.path}staff_role_illustration.png',
                                    desc: 'Manage orders and handle kitchen operations',
                                    type: 'Stuff',
                                  ),
                                ],
                              ),
                            const SizedBox(height: 24),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const Icon(Icons.info_outline_rounded,
                                    color: Color(0xFF71817D), size: 15),
                                const SizedBox(width: 7),
                                Flexible(
                                  child: Text(
                                    context.tr('You can change this choice by restarting the app.'),
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                      color: Color(0xFF71817D),
                                      fontSize: 11.5,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _GlowOrb extends StatelessWidget {
  const _GlowOrb({required this.color, required this.size});
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            boxShadow: [BoxShadow(color: color, blurRadius: 90, spreadRadius: 35)],
          ),
        ),
      );
}
