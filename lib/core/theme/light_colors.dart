import 'package:flutter/material.dart';

abstract final class LightColors {
  static const background = Color(0xFFF5F1E9);
  static const surface = Color(0xFFFFFDF9);
  static const secondarySurface = Color(0xFFEAE4DB);
  static const elevatedSurface = Color(0xFFFFFFFF);
  static const text = Color(0xFF25211C);
  static const secondaryText = Color(0xFF746B61);
  static const border = Color(0xFFDDD5C8);
  static const gold = Color(0xFFE5A93C);
  static const onGold = Color(0xFF231A0C);
  static const goldText = Color(0xFF94600D);
  static const success = Color(0xFF16803B);
  static const error = Color(0xFFC62828);
  static const warning = Color(0xFF9A6700);
}

extension GoodFoodThemeContext on BuildContext {
  bool get usesLightColors =>
      Theme.of(this).extension<GoodFoodLightMode>() != null;

  ColorFilter? get lightPhotoTint => usesLightColors
      ? ColorFilter.mode(
          LightColors.background.withValues(alpha: .90),
          BlendMode.srcOver,
        )
      : null;
}

extension GoodFoodColor on Color {
  Color inTheme(BuildContext context, Color light) =>
      context.usesLightColors ? light : this;
}

extension GoodFoodTextStyle on TextStyle {
  TextStyle inTheme(BuildContext context, Color light) =>
      context.usesLightColors ? copyWith(color: light) : this;
}

// Marks the app's opt-in light palette. Existing standalone widgets keep
// their default colors when hosted outside GoodFood's theme.
class GoodFoodLightMode extends ThemeExtension<GoodFoodLightMode> {
  const GoodFoodLightMode();

  @override
  GoodFoodLightMode copyWith() => this;

  @override
  GoodFoodLightMode lerp(GoodFoodLightMode? other, double t) => this;
}
