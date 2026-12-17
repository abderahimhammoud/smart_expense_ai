import 'package:flutter/material.dart';

// Standard spacing constants
const double kSpace8 = 8.0;
const double kSpace16 = 16.0;
const double kSpace24 = 24.0;

// Global application theme
class AppTheme {
  static const primaryColor = Color(0xFF314AC4);
  static const secondaryColor = Color(0xFF00756B);
  static const backgroundColor = Color(0xFFF5F7FB);
  static const successColor = Color(0xFF007556);
  static const warningColor = Color(0xFFA55500);
  static const errorColor = Color(0xFFBC3045);

  static final light = _theme(false);
  static final dark = _theme(true);

  static ThemeData _theme(bool dark) {
    const navy = Color(0xFF13203B);
    final paper = dark ? const Color(0xFF19243A) : Colors.white;
    final ink = dark ? const Color(0xFFF0F6FF) : navy;
    final edge = dark ? const Color(0xFF303E55) : const Color(0xFFE2E7F0);
    final colors = ColorScheme.fromSeed(
      seedColor: primaryColor,
      brightness: dark ? Brightness.dark : Brightness.light,
      surface: paper,
      onSurface: ink,
      primary: dark ? const Color(0xFF94C6FF) : primaryColor,
      secondary: dark ? const Color(0xFF69E6CC) : secondaryColor,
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
      scaffoldBackgroundColor: dark ? const Color(0xFF101929) : backgroundColor,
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
      dividerTheme: DividerThemeData(color: edge, thickness: 1),
      listTileTheme: ListTileThemeData(
        iconColor: colors.primary,
        titleTextStyle: TextStyle(
          color: ink,
          fontSize: 16,
          fontWeight: FontWeight.w600,
        ),
        subtitleTextStyle: TextStyle(
          color: colors.onSurfaceVariant,
          fontSize: 13,
          height: 1.45,
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      ),
      chipTheme: base.chipTheme.copyWith(
        shape: const StadiumBorder(),
        side: BorderSide(color: edge),
        backgroundColor: paper,
        selectedColor: colors.primaryContainer,
        labelStyle: TextStyle(color: ink, fontWeight: FontWeight.w500),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(48, 50),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(48, 48),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          side: BorderSide(color: colors.primary.withValues(alpha: .35)),
        ),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: dark ? const Color(0xFF101929) : backgroundColor,
        foregroundColor: ink,
        centerTitle: false,
        elevation: 0,
        scrolledUnderElevation: 0,
        titleTextStyle: TextStyle(
          fontSize: 22,
          fontWeight: FontWeight.w800,
          color: ink,
          letterSpacing: -.4,
        ),
      ),
      cardTheme: CardThemeData(
        color: paper,
        elevation: 0,
        margin: const EdgeInsets.symmetric(vertical: 4),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: edge),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        height: 68,
        backgroundColor: paper,
        elevation: 0,
        indicatorColor: dark
            ? const Color(0xFF293E64)
            : const Color(0xFFE6EBFF),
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
        backgroundColor: colors.primary,
        foregroundColor: colors.onPrimary,
        elevation: 0,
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
        fillColor: dark ? const Color(0xFF111B2D) : const Color(0xFFFFFFFF),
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
