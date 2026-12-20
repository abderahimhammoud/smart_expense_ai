import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smart_expense_ai/theme/app_theme.dart';
import 'package:smart_expense_ai/theme/category_style.dart';
import 'package:smart_expense_ai/providers/expense_provider.dart';
import 'package:smart_expense_ai/providers/theme_provider.dart';
import 'package:smart_expense_ai/providers/budget_provider.dart';
import 'package:smart_expense_ai/services/storage_service.dart';
import 'package:smart_expense_ai/coach/coach_screen.dart';
import 'package:smart_expense_ai/coach/provider.dart';
import 'package:smart_expense_ai/coach/settings.dart';
import 'package:smart_expense_ai/photo_expense/photo_screen.dart';
import 'package:smart_expense_ai/widgets/financial_overview_card.dart';
import 'package:smart_expense_ai/widgets/modern_bottom_nav.dart';
import 'package:smart_expense_ai/screens/home_shell.dart';
import 'package:smart_expense_ai/screens/expenses_form_screen.dart';
import 'package:smart_expense_ai/screens/stats_screen.dart';
import 'package:smart_expense_ai/screens/settings_screen.dart';

import 'app_theme_test.dart' show contrast;

void main() {
  final theme = AppTheme.dark;
  final c = theme.colorScheme;
  test('Contraste du texte et des contrôles sur les trois niveaux', () {
    expect(c.surfaceContainerHigh, const Color(0xff282828));
    expect(c.error, const Color(0xffffb4ab));
    expect(c.budgetWarning, const Color(0xfff5d58b));
    for (final surface in [
      theme.scaffoldBackgroundColor,
      c.surface,
      c.surfaceContainerHigh,
    ]) {
      for (final ink in [
        c.onSurface,
        c.onSurfaceVariant,
        c.primary,
        c.tertiary,
        c.error,
        c.budgetSuccess,
        c.budgetWarning,
      ]) {
        expect(
          contrast(ink, surface),
          greaterThanOrEqualTo(4.5),
          reason: '$ink sur $surface',
        );
      }
      expect(
        contrast(
          theme.inputDecorationTheme.enabledBorder!.borderSide.color,
          surface,
        ),
        greaterThanOrEqualTo(3),
      );
    }
    expect(
      contrast(AppColors.errorOnLime, c.primaryContainer),
      greaterThanOrEqualTo(4.5),
    );
    for (final category in [
      'Transport',
      'Alimentation',
      'Études',
      'Logement',
      'Santé',
      'Loisirs',
      'Communication',
      'Autres',
    ]) {
      final color = categoryBackgroundColor(category);
      expect(
        contrast(color, c.surfaceContainerHighest),
        greaterThanOrEqualTo(3),
      );
      expect(
        contrast(
          c.onSurfaceVariant,
          Color.alphaBlend(color.withValues(alpha: .09), c.surface),
        ),
        greaterThanOrEqualTo(4.5),
      );
    }
  });

  testWidgets(
    'Le mode système suit la plateforme sans perdre le masquage ni la navigation',
    (t) async {
      SharedPreferences.setMockInitialValues({});
      final store = StorageService();
      final prefs = ThemeProvider(storage: store);
      addTearDown(prefs.dispose);
      final platform = t.platformDispatcher;
      addTearDown(platform.clearPlatformBrightnessTestValue);
      platform.platformBrightnessTestValue = Brightness.dark;
      await t.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider(create: (_) => ExpenseProvider()),
            ChangeNotifierProvider(create: (_) => BudgetProvider()),
          ],
          child: ListenableBuilder(
            listenable: prefs,
            builder: (_, _) => MaterialApp(
              theme: AppTheme.light,
              darkTheme: theme,
              themeMode: prefs.mode,
              home: const HomeShell(),
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      final nav = find.byType(ModernBottomNav);
      Brightness current() => Theme.of(t.element(nav)).brightness;
      expect(current(), Brightness.dark);
      final card = find.descendant(
        of: find.byType(FinancialOverviewCard),
        matching: find.byType(Card),
      );
      final surface = find
          .descendant(of: card, matching: find.byType(Material))
          .first;
      expect(t.widget<Material>(surface).color, c.surface);
      final wallet = find.descendant(
        of: card,
        matching: find.byIcon(Icons.account_balance_wallet_outlined),
      );
      final accent = find
          .ancestor(of: wallet, matching: find.byType(Container))
          .first;
      expect(
        (t.widget<Container>(accent).decoration as BoxDecoration).color,
        c.primaryContainer,
      );
      await t.tap(find.byTooltip('Masquer les montants'));
      await t.pumpAndSettle();
      await t.tap(find.byTooltip('Statistiques'));
      await t.pumpAndSettle();
      platform.platformBrightnessTestValue = Brightness.light;
      await t.pumpAndSettle();
      expect(current(), Brightness.light);
      expect(find.byType(StatsScreen), findsOneWidget);
      await prefs.setMode(ThemeMode.dark);
      await t.pumpAndSettle();
      expect(await ThemeProvider.loadMode(store), ThemeMode.dark);
      expect(current(), Brightness.dark);
      expect(t.widget<ModernBottomNav>(nav).selectedIndex, 2);
      await t.tap(find.byTooltip('Accueil'));
      await t.pumpAndSettle();
      expect(find.byTooltip('Afficher les montants'), findsOneWidget);
    },
  );

  testWidgets('Dialogue et feuille modale sombres avec navigation au clavier', (
    t,
  ) async {
    await t.pumpWidget(
      MaterialApp(
        theme: theme,
        home: const Scaffold(body: TextField()),
      ),
    );
    await t.sendKeyEvent(LogicalKeyboardKey.tab);
    await t.pump();
    final field = t.widget<EditableText>(find.byType(EditableText));
    expect(field.focusNode.hasFocus, isTrue);
    expect(field.cursorColor, c.primary);
    final context = t.element(find.byType(Scaffold));
    for (final modal in [false, true]) {
      if (modal) {
        showModalBottomSheet<void>(
          context: context,
          builder: (_) => const Text('Feuille'),
        );
      } else {
        showDialog<void>(
          context: context,
          builder: (_) => const AlertDialog(title: Text('Dialogue')),
        );
      }
      await t.pumpAndSettle();
      final surface = find.ancestor(
        of: find.text(modal ? 'Feuille' : 'Dialogue'),
        matching: find.byType(Material),
      );
      expect(t.widget<Material>(surface.first).color, c.surfaceContainerHigh);
      Navigator.pop(context);
      await t.pumpAndSettle();
    }
  });

  for (final screen in const <Widget>[
    ExpensesFormScreen(),
    StatsScreen(),
    SettingsScreen(),
    CoachScreen(),
    PhotoExpenseScreen(),
  ]) {
    testWidgets('${screen.runtimeType} sombre à 320 dp et 200 %', (t) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(320, 640);
      t.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(t.view.reset);
      addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
      final e = ExpenseProvider(), b = BudgetProvider();
      final settings = CoachSettingsProvider(StorageService());
      await t.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider(create: (_) => e),
            ChangeNotifierProvider(create: (_) => b),
            ChangeNotifierProvider(create: (_) => settings),
            ChangeNotifierProvider(
              create: (_) => CoachProvider(e, b, settings),
            ),
          ],
          child: MaterialApp(theme: theme, home: screen),
        ),
      );
      await t.pumpAndSettle();
      final context = t.element(find.byWidget(screen));
      expect(Theme.of(context).colorScheme.surface, AppColors.darkSurface);
      expect(MediaQuery.textScalerOf(context).scale(14), 28);
      expect(t.takeException(), isNull);
    });
  }
}
