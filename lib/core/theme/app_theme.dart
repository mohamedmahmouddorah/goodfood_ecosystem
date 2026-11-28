import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../constants/app_colors.dart';
import 'light_colors.dart';

class AppTheme {
  static ThemeData light(String fontFamily) => ThemeData(
    useMaterial3: true,
    fontFamily: fontFamily,
    fontFamilyFallback: const ['NotoSansArabic'],
    scaffoldBackgroundColor: LightColors.background,
    colorScheme: const ColorScheme.light(
      primary: LightColors.gold,
      onPrimary: LightColors.onGold,
      primaryContainer: LightColors.secondarySurface,
      onPrimaryContainer: LightColors.text,
      secondary: LightColors.goldText,
      onSecondary: LightColors.elevatedSurface,
      secondaryContainer: LightColors.secondarySurface,
      onSecondaryContainer: LightColors.text,
      tertiary: LightColors.success,
      onTertiary: LightColors.elevatedSurface,
      surface: LightColors.surface,
      surfaceBright: LightColors.elevatedSurface,
      surfaceDim: LightColors.secondarySurface,
      surfaceContainerLowest: LightColors.elevatedSurface,
      surfaceContainerLow: LightColors.surface,
      surfaceContainer: LightColors.surface,
      surfaceContainerHigh: LightColors.elevatedSurface,
      surfaceContainerHighest: LightColors.secondarySurface,
      onSurface: LightColors.text,
      onSurfaceVariant: LightColors.secondaryText,
      outline: LightColors.border,
      outlineVariant: LightColors.border,
      error: LightColors.error,
      onError: LightColors.elevatedSurface,
    ),
    extensions: const [GoodFoodLightMode()],
    appBarTheme: const AppBarTheme(
      backgroundColor: LightColors.background,
      foregroundColor: LightColors.text,
    ),
    dividerColor: LightColors.border,
  );

  static ThemeData get darkTheme {
    return ThemeData(
      brightness: Brightness.dark,
      scaffoldBackgroundColor: AppColors.background,
      primaryColor: AppColors.primaryGold,
      fontFamily: GoogleFonts.inter().fontFamily,
      colorScheme: const ColorScheme.dark(
        primary: AppColors.primaryGold,
        surface: AppColors.cardBackground,
      ),
      useMaterial3: true,
    );
  }
}
