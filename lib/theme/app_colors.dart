import 'package:flutter/material.dart';

abstract final class AppColors {
  static const background = Color(0xFFF4F4F2);
  static const surface = Color(0xFFFFFFFF);
  static const ink = Color(0xFF202020);
  static const muted = Color(0xFF666666);
  static const border = Color(0xFFE7E7E7);
  static const lime = Color(0xFFC6F69B);
  static const ai = Color(0xFFC4B5FD);
  static const success = Color(0xFF27834B);
  static const warning = Color(0xFFB45309);
  static const error = Color(0xFFDC2626);

  static const darkBackground = Color(0xFF121212);
  static const darkSurface = Color(0xFF1E1E1E);
  static const darkElevated = Color(0xFF282828);
  static const darkControl = Color(0xFF808080);
  static const darkInk = background;
  static const errorOnLime = Color(0xFF862327);
  static const darkMuted = Color(0xFFA8A8A8);
  static const darkBorder = Color(0xFF333333);
  static const darkSuccess = Color(0xFF86DAA1);
  static const darkWarning = Color(0xFFF5D58B);
  static const darkError = Color(0xFFFFB4AB);

  static const shadow = Color(0x18000000);
  static const transparent = Colors.transparent;

  static ColorScheme scheme(Brightness brightness) {
    final dark = brightness == Brightness.dark;
    final paper = dark ? darkSurface : surface;
    final text = dark ? darkInk : ink;
    final canvas = dark ? darkBackground : background;
    final edge = dark ? darkBorder : border;
    final secondaryText = dark ? darkMuted : muted;
    return ColorScheme.fromSeed(
      seedColor: lime,
      brightness: brightness,
      primary: dark ? lime : ink,
      onPrimary: dark ? ink : surface,
      primaryContainer: lime,
      onPrimaryContainer: ink,
      secondary: lime,
      onSecondary: ink,
      secondaryContainer: lime,
      onSecondaryContainer: ink,
      tertiary: ai,
      onTertiary: ink,
      tertiaryContainer: ai,
      onTertiaryContainer: ink,
      error: dark ? darkError : error,
      onError: dark ? ink : surface,
      surface: paper,
      onSurface: text,
      onSurfaceVariant: secondaryText,
      surfaceContainerLowest: canvas,
      surfaceContainerLow: paper,
      surfaceContainer: paper,
      surfaceContainerHigh: dark ? darkElevated : background,
      surfaceContainerHighest: edge,
      surfaceTint: transparent,
      outline: secondaryText,
      outlineVariant: edge,
      inverseSurface: dark ? darkInk : ink,
      onInverseSurface: dark ? ink : surface,
      inversePrimary: dark ? ink : lime,
    );
  }
}

extension BudgetColors on ColorScheme {
  Color get budgetSuccess =>
      brightness == Brightness.dark ? AppColors.darkSuccess : AppColors.success;
  Color get budgetWarning =>
      brightness == Brightness.dark ? AppColors.darkWarning : AppColors.warning;
  Color get budgetPrimary => primary;
}
