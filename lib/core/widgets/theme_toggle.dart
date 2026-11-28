import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../constants/app_colors.dart';
import '../localization/goodfood_localizations.dart';
import '../theme/light_colors.dart';
import '../theme/theme_cubit.dart';
import 'app_snack_bar.dart';

class ThemeToggle extends StatelessWidget {
  const ThemeToggle({super.key});

  @override
  Widget build(BuildContext context) {
    final cubit = context.watch<ThemeCubit?>();
    if (cubit == null) return const SizedBox.shrink();
    final light = cubit.state == ThemeMode.light;
    return IconButton(
      tooltip: context.tr(light ? 'Use dark theme' : 'Use light theme'),
      iconSize: 20,
      constraints: const BoxConstraints.tightFor(width: 48, height: 48),
      color: AppColors.primaryGold.inTheme(context, LightColors.goldText),
      icon: Icon(light ? Icons.dark_mode_outlined : Icons.light_mode_outlined),
      onPressed: () async {
        try {
          await cubit.toggle();
        } catch (_) {
          if (!context.mounted) return;
          showAppSnackBar(
            context,
            message: 'Could not save theme preference.',
            kind: FeedbackKind.error,
          );
        }
      },
    );
  }
}
