import 'package:flutter/material.dart';

abstract final class AppTypography {
  static const family = 'Plus Jakarta Sans';

  static TextTheme resolve(TextTheme base, ColorScheme colors) {
    final text = base.apply(
      fontFamily: family,
      bodyColor: colors.onSurface,
      displayColor: colors.onSurface,
    );
    return text.copyWith(
      displaySmall: text.displaySmall!.copyWith(
        fontSize: 34,
        fontWeight: FontWeight.w700,
        height: 1.2,
        letterSpacing: -1,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
      headlineSmall: text.headlineSmall!.copyWith(
        fontSize: 26,
        fontWeight: FontWeight.w700,
        height: 1.25,
        letterSpacing: -.6,
      ),
      titleLarge: text.titleLarge!.copyWith(
        fontSize: 20,
        fontWeight: FontWeight.w600,
        height: 1.3,
        letterSpacing: -.3,
      ),
      titleMedium: text.titleMedium!.copyWith(
        fontSize: 16,
        fontWeight: FontWeight.w600,
        height: 1.4,
      ),
      bodyMedium: text.bodyMedium!.copyWith(
        fontSize: 14,
        fontWeight: FontWeight.w400,
        height: 1.5,
      ),
      bodySmall: text.bodySmall!.copyWith(
        color: colors.onSurfaceVariant,
        fontSize: 12,
        fontWeight: FontWeight.w400,
        height: 1.5,
      ),
      labelLarge: text.labelLarge!.copyWith(fontWeight: FontWeight.w600),
    );
  }
}
