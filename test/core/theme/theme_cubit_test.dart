import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:goodfood_ecosystem/core/localization/app_locale_cubit.dart';
import 'package:goodfood_ecosystem/core/theme/app_theme.dart';
import 'package:goodfood_ecosystem/core/theme/light_colors.dart';
import 'package:goodfood_ecosystem/core/theme/theme_cubit.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test(
    'defaults to dark and restores theme independently of language',
    () async {
      SharedPreferences.setMockInitialValues({});
      final preferences = await SharedPreferences.getInstance();
      final theme = ThemeCubit(preferences);
      final locale = AppLocaleCubit(preferences);
      addTearDown(locale.close);

      expect(theme.state, ThemeMode.dark);
      await theme.toggle();
      await locale.select('ar');
      expect(theme.state, ThemeMode.light);
      await theme.close();

      final restored = ThemeCubit(await SharedPreferences.getInstance());
      addTearDown(restored.close);
      expect(restored.state, ThemeMode.light);
      expect(preferences.getString(AppLocaleCubit.preferenceKey), 'ar');

      await Future.wait([
        restored.toggle(),
        restored.toggle(),
        restored.toggle(),
      ]);
      expect(restored.state, ThemeMode.dark);
      expect(preferences.getBool(ThemeCubit.preferenceKey), isFalse);
    },
  );

  test('light scheme uses the warm GoodFood tokens', () {
    final theme = AppTheme.light('Arimo');
    final scheme = theme.colorScheme;
    expect(theme.brightness, Brightness.light);
    expect(theme.scaffoldBackgroundColor, const Color(0xFFF5F1E9));
    expect(scheme.surface, const Color(0xFFFFFDF9));
    expect(scheme.surfaceContainerHighest, const Color(0xFFEAE4DB));
    expect(scheme.surfaceBright, const Color(0xFFFFFFFF));
    expect(scheme.onSurface, const Color(0xFF25211C));
    expect(scheme.onSurfaceVariant, const Color(0xFF746B61));
    expect(scheme.outline, const Color(0xFFDDD5C8));
    expect(scheme.primary, const Color(0xFFE5A93C));
    expect(scheme.onPrimary, const Color(0xFF231A0C));
    expect(scheme.secondary, const Color(0xFF94600D));
    expect(scheme.tertiary, const Color(0xFF16803B));
    expect(scheme.error, const Color(0xFFC62828));
    expect(LightColors.warning, const Color(0xFF9A6700));
  });
}
