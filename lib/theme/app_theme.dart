import 'package:flutter/material.dart';

// Standard spacing constants
const double kSpace8 = 8.0;
const double kSpace16 = 16.0;
const double kSpace24 = 24.0;

// Global application theme
class AppTheme {
  // Main colors
  static const Color primaryColor = Color(0xFF0F766E);
  static const Color secondaryColor = Color(0xFF2563EB);
  static const Color backgroundColor = Color(0xFFF4F7FB);

  // Budget status colors
  static const Color successColor = Color(0xFF059669);
  static const Color warningColor = Color(0xFFD97706);
  static const Color errorColor = Color(0xFFDC2626);

  // Light theme
  static final ThemeData light = ThemeData(
    useMaterial3: true,

    brightness: Brightness.light,

    colorScheme: ColorScheme.fromSeed(
      seedColor: primaryColor,
      secondary: secondaryColor,
      error: errorColor,
    ),

    scaffoldBackgroundColor: backgroundColor,

    // AppBar style
    appBarTheme: const AppBarTheme(
      centerTitle: true,
      elevation: 0,
      backgroundColor: primaryColor,
      foregroundColor: Colors.white,
    ),

    // Button style
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: primaryColor,
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(
          horizontal: kSpace24,
          vertical: kSpace16,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    ),

    // Input field style
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Colors.white,

      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),

      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: primaryColor, width: 2),
      ),
    ),
  );

  static final _darkColors = ColorScheme.fromSeed(
    seedColor: primaryColor,
    brightness: Brightness.dark,
    secondary: const Color(0xFFADC6FF),
    onSecondary: const Color(0xFF002E69),
  );

  // Les composants Material 3 héritent des surfaces et contrastes du schéma.
  static final ThemeData dark = ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    colorScheme: _darkColors,
    scaffoldBackgroundColor: _darkColors.surface,
    appBarTheme: AppBarTheme(
      centerTitle: true,
      elevation: 0,
      backgroundColor: _darkColors.surfaceContainer,
      foregroundColor: _darkColors.onSurface,
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: light.elevatedButtonTheme.style!.copyWith(
        backgroundColor: WidgetStatePropertyAll(_darkColors.primary),
        foregroundColor: WidgetStatePropertyAll(_darkColors.onPrimary),
      ),
    ),
    inputDecorationTheme: light.inputDecorationTheme.copyWith(
      fillColor: _darkColors.surfaceContainerHighest,
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: _darkColors.primary, width: 2),
      ),
    ),
  );
}

extension BudgetColors on ColorScheme {
  Color get budgetSuccess => brightness == Brightness.dark
      ? const Color(0xFF69DBAD)
      : AppTheme.successColor;
  Color get budgetWarning => brightness == Brightness.dark
      ? const Color(0xFFFFBE69)
      : AppTheme.warningColor;
  Color get budgetPrimary =>
      brightness == Brightness.dark ? primary : AppTheme.primaryColor;
}
