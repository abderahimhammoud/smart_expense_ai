import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_expense_ai/theme/app_theme.dart';
import 'package:smart_expense_ai/theme/category_style.dart';

double contrast(Color a, Color b) {
  final x = a.computeLuminance() + .05;
  final y = b.computeLuminance() + .05;
  return x > y ? x / y : y / x;
}

void main() {
  for (final theme in [AppTheme.light, AppTheme.dark]) {
    final colors = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;

    group(theme.brightness.name, () {
      test('Palette Material 3 et contraste des surfaces', () {
        expect(theme.useMaterial3, isTrue);
        expect(
          theme.scaffoldBackgroundColor,
          Color(dark ? 0xFF121212 : 0xFFF4F4F2),
        );
        expect(colors.surface, Color(dark ? 0xFF1E1E1E : 0xFFFFFFFF));
        expect(colors.primary, Color(dark ? 0xFFC6F69B : 0xFF202020));
        expect(colors.onSurface, Color(dark ? 0xFFF4F4F2 : 0xFF202020));
        expect(colors.onSurfaceVariant, Color(dark ? 0xFFA8A8A8 : 0xFF666666));
        expect(colors.outlineVariant, Color(dark ? 0xFF333333 : 0xFFE7E7E7));
        expect(colors.secondary, const Color(0xFFC6F69B));
        expect(colors.tertiary, const Color(0xFFC4B5FD));
        for (final (background, foreground) in [
          (colors.primary, colors.onPrimary),
          (colors.secondary, colors.onSecondary),
          (colors.tertiary, colors.onTertiary),
          (colors.error, colors.onError),
          (colors.surface, colors.onSurface),
          (theme.scaffoldBackgroundColor, colors.onSurfaceVariant),
          (colors.surface, colors.budgetSuccess),
          (colors.surface, colors.budgetWarning),
          (colors.surface, colors.error),
        ]) {
          expect(
            contrast(background, foreground),
            greaterThanOrEqualTo(4.5),
            reason: '$foreground sur $background',
          );
        }
      });

      test('Hiérarchie et police locales', () {
        final text = theme.textTheme;
        for (final (style, size, weight) in [
          (text.displaySmall!, 34, FontWeight.w700),
          (text.headlineSmall!, 26, FontWeight.w700),
          (text.titleLarge!, 20, FontWeight.w600),
          (text.titleMedium!, 16, FontWeight.w600),
          (text.bodyMedium!, 14, FontWeight.w400),
          (text.bodySmall!, 12, FontWeight.w400),
        ]) {
          expect(style.fontFamily, 'Plus Jakarta Sans');
          expect(style.fontSize, size);
          expect(style.fontWeight, weight);
        }
      });

      test('Surfaces, navigation et actions', () {
        expect(theme.cardTheme.color, colors.surface);
        final raised = dark ? const Color(0xFF282828) : colors.surface;
        expect(theme.dialogTheme.backgroundColor, raised);
        expect(theme.bottomSheetTheme.modalBackgroundColor, raised);
        expect(theme.inputDecorationTheme.fillColor, colors.surface);
        expect(theme.progressIndicatorTheme.color, colors.primary);
        final selected = {WidgetState.selected};
        final nav = theme.navigationBarTheme;
        expect(
          contrast(
            nav.indicatorColor!,
            nav.iconTheme!.resolve(selected)!.color!,
          ),
          greaterThanOrEqualTo(3),
        );
        expect(
          contrast(
            theme.chipTheme.selectedColor!,
            WidgetStateProperty.resolveAs(
              theme.chipTheme.labelStyle!,
              selected,
            ).color!,
          ),
          greaterThanOrEqualTo(4.5),
        );
        for (final style in [
          theme.filledButtonTheme.style,
          theme.elevatedButtonTheme.style,
          theme.textButtonTheme.style,
          theme.outlinedButtonTheme.style,
        ]) {
          expect(
            style!.minimumSize!.resolve({})!.height,
            greaterThanOrEqualTo(48),
          );
          expect(style.shape!.resolve({}), isA<StadiumBorder>());
        }
      });
    });
  }

  test('Les catégories ont un premier plan lisible sur leur pastel', () {
    for (final (name, hex) in [
      ('Alimentation', 0xFFFFB99A),
      ('Transport', 0xFFB5EAF5),
      ('Études', 0xFFC6F69B),
      ('Logement', 0xFFC4B5FD),
      ('Santé', 0xFFF9BED1),
      ('Loisirs', 0xFFFCEB99),
    ]) {
      expect(categoryBackgroundColor(name), Color(hex));
      for (final theme in [AppTheme.light, AppTheme.dark]) {
        expect(
          contrast(categoryColor(name), theme.colorScheme.surface),
          greaterThanOrEqualTo(3),
          reason: name,
        );
      }
      expect(
        contrast(categoryForegroundColor, categoryBackgroundColor(name)),
        greaterThanOrEqualTo(4.5),
        reason: name,
      );
    }
  });

  testWidgets('Le thème respecte les préférences d’accessibilité', (
    tester,
  ) async {
    for (final reduced in [false, true]) {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: MediaQuery(
            data: MediaQueryData(
              textScaler: TextScaler.linear(1.5),
              disableAnimations: reduced,
            ),
            child: Builder(
              builder: (context) {
                expect(
                  AppMotion.duration(context),
                  reduced ? Duration.zero : AppMotion.standard,
                );
                return const Scaffold(body: Text('Montant (MAD)'));
              },
            ),
          ),
        ),
      );
      final label = tester.widget<RichText>(find.byType(RichText).first);
      expect(label.textScaler.scale(14), 21);
    }
  });
}
