import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app_colors.dart';
import 'app_spacing.dart';
import 'app_typography.dart';

export 'app_colors.dart';
export 'app_spacing.dart';
export 'app_typography.dart';

abstract final class AppTheme {
  // Compatibilité avec les écrans utilisant encore la palette statique.
  static const primaryColor = AppColors.ink;
  static const secondaryColor = AppColors.lime;
  static const backgroundColor = AppColors.background;
  static const successColor = AppColors.success;
  static const warningColor = AppColors.warning;
  static const errorColor = AppColors.error;

  static final light = _theme(Brightness.light);
  static final dark = _theme(Brightness.dark);

  static ThemeData _theme(Brightness brightness) {
    final colors = AppColors.scheme(brightness);
    final base = ThemeData(
      useMaterial3: true,
      colorScheme: colors,
      fontFamily: AppTypography.family,
    );
    final text = AppTypography.resolve(base.textTheme, colors);
    final ink = colors.onSurface;
    final paper = colors.surface;
    final dark = brightness == Brightness.dark;
    final raised = dark ? colors.surfaceContainerHigh : paper;
    final background = colors.surfaceContainerLowest;
    final edge = BorderSide(color: colors.outlineVariant);
    final controlEdge = dark
        ? const BorderSide(color: AppColors.darkControl)
        : BorderSide(color: colors.outline);
    const pill = StadiumBorder();
    const buttonSize = Size(48, 48);
    const buttonPadding = EdgeInsets.symmetric(
      horizontal: kSpace20,
      vertical: kSpace12,
    );
    final button = ButtonStyle(
      foregroundBuilder: AppMotion.buttonContent,
      shape: const WidgetStatePropertyAll(pill),
      textStyle: WidgetStatePropertyAll(text.labelLarge),
      minimumSize: const WidgetStatePropertyAll(buttonSize),
      padding: const WidgetStatePropertyAll(buttonPadding),
      animationDuration: AppMotion.fast,
    );
    final field = OutlineInputBorder(
      borderRadius: AppRadii.field,
      borderSide: controlEdge,
    );

    return base.copyWith(
      scaffoldBackgroundColor: background,
      textTheme: text,
      canvasColor: paper,
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: SegmentedButton.styleFrom(
          foregroundColor: ink,
          backgroundColor: paper,
          selectedForegroundColor: colors.onSecondaryContainer,
          selectedBackgroundColor: colors.secondaryContainer,
        ),
      ),
      expansionTileTheme: ExpansionTileThemeData(
        textColor: ink,
        collapsedTextColor: ink,
        iconColor: ink,
        collapsedIconColor: ink,
      ),
      popupMenuTheme: dark
          ? PopupMenuThemeData(
              color: raised,
              surfaceTintColor: colors.surfaceTint,
            )
          : base.popupMenuTheme,
      menuTheme: dark
          ? MenuThemeData(
              style: MenuStyle(backgroundColor: WidgetStatePropertyAll(raised)),
            )
          : base.menuTheme,
      datePickerTheme: dark
          ? DatePickerThemeData(
              backgroundColor: raised,
              headerBackgroundColor: paper,
              headerForegroundColor: ink,
            )
          : base.datePickerTheme,
      textSelectionTheme: dark
          ? TextSelectionThemeData(
              cursorColor: colors.primary,
              selectionHandleColor: colors.primary,
              selectionColor: colors.primary.withValues(alpha: .24),
            )
          : base.textSelectionTheme,
      appBarTheme: AppBarTheme(
        backgroundColor: background,
        foregroundColor: ink,
        systemOverlayStyle: dark
            ? SystemUiOverlayStyle.light.copyWith(
                statusBarColor: Colors.transparent,
                systemNavigationBarColor: background,
                systemNavigationBarIconBrightness: Brightness.light,
              )
            : null,
        centerTitle: false,
        elevation: 0,
        scrolledUnderElevation: 0,
        titleTextStyle: text.headlineSmall,
      ),
      cardTheme: CardThemeData(
        color: paper,
        elevation: dark ? 0 : 1,
        shadowColor: AppColors.shadow,
        margin: const EdgeInsets.symmetric(vertical: kSpace4),
        shape: RoundedRectangleBorder(borderRadius: AppRadii.card, side: edge),
      ),
      switchTheme: SwitchThemeData(
        thumbIcon: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? const Icon(Icons.check_rounded)
              : null,
        ),
      ),
      listTileTheme: ListTileThemeData(
        iconColor: ink,
        titleTextStyle: text.titleMedium,
        subtitleTextStyle: text.bodySmall,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: kSpace16,
          vertical: kSpace4,
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        height: 72,
        backgroundColor: paper,
        elevation: 0,
        indicatorColor: colors.secondaryContainer,
        indicatorShape: pill,
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return text.labelMedium!.copyWith(
            fontSize: 11,
            letterSpacing: -.2,
            height: 1.15,
            color: selected ? ink : colors.onSurfaceVariant,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith(
          (states) => IconThemeData(
            color: states.contains(WidgetState.selected)
                ? colors.onSecondaryContainer
                : colors.onSurfaceVariant,
          ),
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: colors.primary,
        foregroundColor: colors.onPrimary,
        elevation: 1,
        shape: const RoundedRectangleBorder(borderRadius: AppRadii.field),
        extendedTextStyle: text.labelLarge,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: button.merge(
          FilledButton.styleFrom(
            backgroundColor: colors.primary,
            foregroundColor: colors.onPrimary,
          ),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: button.merge(
          ElevatedButton.styleFrom(
            backgroundColor: colors.primary,
            foregroundColor: colors.onPrimary,
            elevation: 0,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: button.copyWith(
          foregroundColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.disabled) ? null : ink,
          ),
          side: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.disabled)
                ? edge
                : BorderSide(color: colors.outline),
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        // TextButton.icon ajuste ses marges au facteur de texte.
        style: TextButton.styleFrom(
          foregroundBuilder: AppMotion.buttonContent,
          foregroundColor: ink,
          minimumSize: buttonSize,
          shape: pill,
          animationDuration: AppMotion.fast,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: paper,
        errorMaxLines: 4,
        suffixIconColor: dark ? colors.onSurfaceVariant : null,
        prefixIconColor: colors.onSurfaceVariant,
        contentPadding: const EdgeInsets.all(kSpace16),
        hintStyle: text.bodyMedium!.copyWith(color: colors.onSurfaceVariant),
        border: field,
        enabledBorder: field,
        focusedBorder: field.copyWith(
          borderSide: BorderSide(color: colors.primary, width: 2),
        ),
        errorBorder: field.copyWith(
          borderSide: BorderSide(color: colors.error),
        ),
        focusedErrorBorder: field.copyWith(
          borderSide: BorderSide(color: colors.error, width: 2),
        ),
      ),
      chipTheme: base.chipTheme.copyWith(
        shape: pill,
        side: controlEdge,
        backgroundColor: raised,
        selectedColor: colors.secondaryContainer,
        checkmarkColor: colors.onSecondaryContainer,
        labelStyle: WidgetStateTextStyle.resolveWith(
          (states) => text.labelLarge!.copyWith(
            color: states.contains(WidgetState.selected)
                ? colors.onSecondaryContainer
                : ink,
          ),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: raised,
        shape: const RoundedRectangleBorder(borderRadius: AppRadii.card),
        titleTextStyle: text.titleLarge,
        contentTextStyle: text.bodyMedium,
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: raised,
        modalBackgroundColor: raised,
        shape: const RoundedRectangleBorder(borderRadius: AppRadii.sheet),
        dragHandleColor: colors.outline,
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: colors.inverseSurface,
        contentTextStyle: text.bodyMedium!.copyWith(
          color: colors.onInverseSurface,
        ),
        actionTextColor: colors.inversePrimary,
        shape: const RoundedRectangleBorder(borderRadius: AppRadii.medium),
      ),
      dividerTheme: DividerThemeData(
        color: colors.outlineVariant,
        thickness: 1,
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: colors.primary,
        linearTrackColor: colors.surfaceContainerHighest,
        linearMinHeight: kSpace8,
        borderRadius: AppRadii.small,
      ),
    );
  }
}
