import 'package:flutter/material.dart';

// Standard spacing constants
const double kSpace8 = 8.0;
const double kSpace16 = 16.0;
const double kSpace24 = 24.0;

// Global application theme
class AppTheme {
  static const primaryColor = Color(0xFF0A4DA8);
  static const secondaryColor = Color(0xFF006E88);
  static const backgroundColor = Color(0xFFF2F6FC);
  static const successColor = Color(0xFF007556);
  static const warningColor = Color(0xFFA55500);
  static const errorColor = Color(0xFFBC3045);

  static final light = _theme(false);
  static final dark = _theme(true);

  static ThemeData _theme(bool dark) {
    const navy = Color(0xFF081B43);
    final paper = dark ? const Color(0xFF102447) : Colors.white;
    final ink = dark ? const Color(0xFFF0F6FF) : navy;
    final edge = dark ? const Color(0xFF273D60) : const Color(0xFFDFE8F5);
    final colors = ColorScheme.fromSeed(
      seedColor: primaryColor,
      brightness: dark ? Brightness.dark : Brightness.light,
      surface: paper,
      onSurface: ink,
      primary: dark ? const Color(0xFF94C6FF) : primaryColor,
      secondary: dark ? const Color(0xFF53E6FF) : secondaryColor,
      error: dark ? const Color(0xFFFFA4AC) : errorColor,
      outlineVariant: edge,
      onSurfaceVariant: dark
          ? const Color(0xFFB5C6E1)
          : const Color(0xFF516583),
    );
    final base = ThemeData(useMaterial3: true, colorScheme: colors);
    final field = OutlineInputBorder(
      borderRadius: BorderRadius.circular(16),
      borderSide: BorderSide(color: edge),
    );
    return base.copyWith(
      scaffoldBackgroundColor: dark ? const Color(0xFF06132E) : backgroundColor,
      textTheme: base.textTheme.copyWith(
        titleLarge: TextStyle(
          color: ink,
          fontSize: 20,
          fontWeight: FontWeight.w800,
          letterSpacing: -.45,
        ),
        titleMedium: TextStyle(
          color: ink,
          fontSize: 16,
          fontWeight: FontWeight.w700,
        ),
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: navy,
        foregroundColor: Colors.white,
        centerTitle: false,
        elevation: 0,
        scrolledUnderElevation: 0,
        titleTextStyle: TextStyle(
          fontSize: 21,
          fontWeight: FontWeight.w800,
          color: Colors.white,
          letterSpacing: -.4,
        ),
      ),
      cardTheme: CardThemeData(
        color: paper,
        elevation: 0,
        margin: const EdgeInsets.symmetric(vertical: 4),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
          side: BorderSide(color: edge),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        height: 72,
        backgroundColor: paper,
        elevation: 0,
        indicatorColor: dark
            ? const Color(0xFF19457B)
            : const Color(0xFFD9EEFF),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final active = states.contains(WidgetState.selected);
          return TextStyle(
            fontSize: 11,
            fontWeight: active ? FontWeight.w800 : FontWeight.w500,
            color: active ? colors.primary : colors.onSurfaceVariant,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith(
          (states) => IconThemeData(
            color: states.contains(WidgetState.selected)
                ? colors.primary
                : colors.onSurfaceVariant,
          ),
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: const Color(0xFFFFB21A),
        foregroundColor: navy,
        elevation: 3,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        extendedTextStyle: const TextStyle(
          fontWeight: FontWeight.w800,
          fontSize: 15,
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: colors.primary,
          foregroundColor: colors.onPrimary,
          elevation: 0,
          textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 17),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: dark ? const Color(0xFF0A1B38) : const Color(0xFFF7FAFF),
        prefixIconColor: colors.primary,
        border: field,
        enabledBorder: field,
        focusedBorder: field.copyWith(
          borderSide: BorderSide(color: colors.primary, width: 2),
        ),
      ),
    );
  }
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
