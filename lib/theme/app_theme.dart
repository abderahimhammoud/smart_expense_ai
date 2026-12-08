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
}
