import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smart_expense_ai/coach/models.dart';
import 'package:smart_expense_ai/coach/settings.dart';
import 'package:smart_expense_ai/coach/provider.dart';
import 'package:smart_expense_ai/services/storage_service.dart';
import 'package:smart_expense_ai/utils/formatters.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:smart_expense_ai/providers/budget_provider.dart';
import 'package:smart_expense_ai/providers/expense_provider.dart';
import 'package:smart_expense_ai/routes.dart';
import 'package:smart_expense_ai/screens/dashboard_screen.dart';
import 'package:smart_expense_ai/screens/expenses_form_screen.dart';
import 'package:smart_expense_ai/screens/expenses_screen.dart';
import 'package:smart_expense_ai/screens/home_shell.dart';
import 'package:smart_expense_ai/screens/budget_screen.dart';
import 'package:smart_expense_ai/screens/stats_screen.dart';
import 'package:smart_expense_ai/theme/app_theme.dart';
import 'package:smart_expense_ai/widgets/modern_bottom_nav.dart';

Future<void> openShell(WidgetTester tester) async {
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => ExpenseProvider()),
        ChangeNotifierProvider(create: (_) => BudgetProvider()),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        home: const HomeShell(),
        onGenerateRoute: onGenerateRoute,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
    'Privacy survives restart, covers all four tabs and follows the profile',
    (tester) async {
      SharedPreferences.setMockInitialValues({
        'started:a': true,
        'started:b': true,
      });
      Future<void> open(String owner) async {
        await tester.pumpWidget(
          MultiProvider(
            key: UniqueKey(),
            providers: [
              ChangeNotifierProvider(
                create: (_) => ExpenseProvider(userId: owner),
              ),
              ChangeNotifierProvider(
                create: (_) => BudgetProvider(userId: owner),
              ),
            ],
            child: MaterialApp(theme: AppTheme.light, home: const HomeShell()),
          ),
        );
        await tester.pumpAndSettle();
      }

      await open('a');
      await tester.tap(find.byTooltip('Masquer les montants'));
      await tester.pumpAndSettle();
      await open('b');
      expect(find.byTooltip('Masquer les montants'), findsOneWidget);
      await open('a');
      expect(find.byTooltip('Afficher les montants'), findsOneWidget);
      for (final tab in ['Budget', 'Statistiques', 'Dépenses']) {
        await tester.tap(find.byTooltip(tab));
        await tester.pumpAndSettle();
        expect(find.textContaining('MAD'), findsNothing);
        expect(find.byTooltip('Rapport de dépenses'), findsNothing);
      }
      await tester.tap(find.text('Afficher les montants'));
      await tester.pumpAndSettle();
      await open('a');
      expect(find.byTooltip('Masquer les montants'), findsOneWidget);
    },
  );

  testWidgets(
    'Home and Budget share unpaid costs, daily explanation and privacy',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final month = monthKey(DateTime.now());
      final settings = CoachSettingsProvider(StorageService());
      await settings.put(const FixedCost('rent', 'Loyer', 400));
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider(create: (_) => ExpenseProvider()),
            ChangeNotifierProvider(
              create: (_) => BudgetProvider()..setLimit(month, 1000),
            ),
            ChangeNotifierProvider(create: (_) => settings),
            ChangeNotifierProvider(
              create: (context) => CoachProvider(
                context.read<ExpenseProvider>(),
                context.read<BudgetProvider>(),
                settings,
              ),
            ),
          ],
          child: MaterialApp(theme: AppTheme.light, home: const HomeShell()),
        ),
      );
      await tester.pumpAndSettle();
      Future<void> tap(String label) async {
        final control = find.byTooltip(label);
        await tester.ensureVisible(control);
        await tester.pumpAndSettle();
        await tester.tap(control);
        await tester.pumpAndSettle();
      }

      expect(find.text('600,00 MAD'), findsOneWidget);
      await tap('Calcul du budget quotidien');
      expect(find.textContaining('ce matin (600,00 MAD)'), findsOneWidget);
      await tester.tap(find.text('Fermer'));
      await tester.pumpAndSettle();
      await tap('Masquer les montants');
      await tap('Budget');
      expect(find.textContaining('MAD'), findsNothing);
      await tap('Afficher les montants');
      expect(find.text('600,00 MAD'), findsOneWidget);
      await settings.setPaid('rent', month, true);
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();
      expect(find.text('Charges à payer'), findsNothing);
      await tap('Accueil');
      expect(find.text('600,00 MAD'), findsNothing);
      expect(find.text('1000,00 MAD'), findsWidgets);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets('Back goes home and double tapping add opens one form', (
    tester,
  ) async {
    await openShell(tester);
    await tester.tap(find.byTooltip('Statistiques'));
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(DashboardScreen), findsOneWidget);
    final add = find.byTooltip('Ajouter une dépense');
    await tester.tap(add);
    await tester.tap(add, warnIfMissed: false);
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.byType(DashboardScreen), findsOneWidget);
  });

  testWidgets('La recherche reste active quand le clavier réduit la hauteur', (
    tester,
  ) async {
    await openShell(tester);
    await tester.tap(find.byTooltip('Dépenses'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'trajet');
    addTearDown(tester.view.resetViewInsets);
    tester.view.viewInsets = FakeViewPadding(
      bottom: 260 * tester.view.devicePixelRatio,
    );
    await tester.pumpAndSettle();
    expect(
      tester.widget<EditableText>(find.byType(EditableText)).focusNode.hasFocus,
      isTrue,
    );
    expect(find.text('trajet'), findsOneWidget);
    await tester.tap(find.byTooltip('Accueil'));
    await tester.pumpAndSettle();
    expect(tester.testTextInput.isVisible, isFalse);
  });

  testWidgets(
    'Les quatre destinations conservent la recherche et le Provider',
    (tester) async {
      await openShell(tester);
      final provider = tester
          .element(find.byType(HomeShell))
          .read<ExpenseProvider>();
      for (final (name, screen, index) in [
        ('Dépenses', ExpensesScreen, 1),
        ('Statistiques', StatsScreen, 2),
        ('Budget', BudgetScreen, 3),
        ('Accueil', DashboardScreen, 0),
      ]) {
        await tester.tap(find.byTooltip(name));
        await tester.pumpAndSettle();
        expect(find.byType(screen), findsOneWidget);
        expect(
          tester
              .widget<ModernBottomNav>(find.byType(ModernBottomNav))
              .selectedIndex,
          index,
        );
        if (index == 1) {
          await tester.enterText(find.byType(TextField), 'trajet');
          await tester.pumpAndSettle();
        }
      }
      await tester.tap(find.byTooltip('Dépenses'));
      await tester.pumpAndSettle();
      expect(find.text('trajet'), findsOneWidget);
      expect(
        tester.element(find.byType(ExpensesScreen)).read<ExpenseProvider>(),
        same(provider),
      );
    },
  );

  testWidgets('Retour aux statistiques après annulation puis enregistrement', (
    tester,
  ) async {
    await openShell(tester);
    await tester.tap(find.byTooltip('Statistiques'));
    await tester.pumpAndSettle();
    for (final save in [false, true]) {
      await tester.tap(find.byTooltip('Ajouter une dépense'));
      await tester.pumpAndSettle();
      expect(find.byType(ExpensesFormScreen), findsOneWidget);
      if (save) {
        await tester.enterText(
          find.byKey(const ValueKey('expense-description')),
          'Transport',
        );
        await tester.enterText(
          find.byKey(const ValueKey('expense-amount')),
          '10',
        );
        final submit = find.text('Enregistrer la dépense');
        await tester.ensureVisible(submit);
        await tester.tap(submit);
      } else {
        await tester.pageBack();
      }
      await tester.pumpAndSettle();
      expect(find.byType(StatsScreen), findsOneWidget);
      expect(
        tester.element(find.byType(HomeShell)).read<ExpenseProvider>().all,
        hasLength(save ? 1 : 0),
      );
    }
  });

  for (final (size, scale) in [
    (const Size(800, 360), 1.0),
    (const Size(800, 360), 2.0),
    (const Size(320, 640), 2.0),
  ]) {
    testWidgets('Liste vide accessible à $size × $scale', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = size;
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await openShell(tester);
      await tester.tap(find.byTooltip('Dépenses'));
      await tester.pumpAndSettle();
      final last = find.text('Vos dépenses apparaîtront ici.');
      if (last.evaluate().isEmpty) {
        await tester.drag(find.byType(ExpensesScreen), const Offset(0, -260));
        await tester.pumpAndSettle();
      }
      await tester.ensureVisible(last);
      await tester.pumpAndSettle();
      expect(last.hitTestable(), findsOneWidget);
      expect(
        tester.getBottomLeft(last).dy,
        lessThanOrEqualTo(tester.getTopLeft(find.byType(ModernBottomNav)).dy),
      );
      expect(tester.takeException(), isNull);
    });
  }
}
