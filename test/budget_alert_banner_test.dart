import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:smart_expense_ai/models/expense.dart';
import 'package:smart_expense_ai/providers/budget_provider.dart';
import 'package:smart_expense_ai/providers/expense_provider.dart';
import 'package:smart_expense_ai/screens/dashboard_screen.dart';
import 'package:smart_expense_ai/services/budget_calc.dart';
import 'package:smart_expense_ai/theme/app_theme.dart';
import 'package:smart_expense_ai/utils/formatters.dart';
import 'package:smart_expense_ai/widgets/budget_alert_banner.dart';
import 'package:smart_expense_ai/widgets/budget_progress_card.dart';

void main() {
  // Les éléments de hauteur nulle sont ignorés par défaut dans une ListView.
  final banner = find.byType(BudgetAlertBanner, skipOffstage: false);
  final warning = find.byIcon(Icons.warning_amber_rounded);
  final error = find.byIcon(Icons.error_outline);

  Widget scenario(double spent, {double? limit = 1000, double scale = 1}) {
    return MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(
        body: MediaQuery(
          data: MediaQueryData(textScaler: TextScaler.linear(scale)),
          child: ListView(
            padding: const EdgeInsets.all(kSpace16),
            children: [
              BudgetAlertBanner(
                budgetInfo: BudgetCalc.calculate(limit: limit, spent: spent),
              ),
            ],
          ),
        ),
      ),
    );
  }

  for (final (name, limit, spent) in [
    ('sans budget', null, 1200.0),
    ('à 0 %', 1000.0, 0.0),
    ('à 79 %', 1000.0, 790.0),
  ]) {
    testWidgets('Aucun espace ni alerte $name', (tester) async {
      await tester.pumpWidget(scenario(spent, limit: limit));
      expect(tester.getSize(banner).height, 0);
      expect(find.byType(Icon), findsNothing);
    });
  }

  for (final (spent, percent, balance) in [
    (800.0, '80', '200,00'),
    (855.5, '85,55', '144,50'),
    (900.0, '90', '100,00'),
  ]) {
    testWidgets('Avertissement à $percent %', (tester) async {
      await tester.pumpWidget(scenario(spent));
      expect(
        find.text(spent >= 900 ? 'Budget presque épuisé' : 'Attention !'),
        findsOneWidget,
      );
      expect(find.textContaining('$percent % de votre budget'), findsOneWidget);
      expect(find.textContaining('Il vous reste $balance MAD'), findsOneWidget);
      expect(tester.widget<Icon>(warning).color, AppTheme.warningColor);
      expect(error, findsNothing);
    });
  }

  testWidgets('À 100 % le budget est épuisé sans dépassement', (tester) async {
    await tester.pumpWidget(scenario(1000));
    expect(find.text('Budget entièrement consommé'), findsOneWidget);
    expect(find.textContaining('100 %'), findsOneWidget);
    expect(tester.widget<Icon>(warning).color, AppTheme.warningColor);
    expect(error, findsNothing);
  });

  for (final (spent, amount) in [(1010.0, '10,00'), (1200.0, '200,00')]) {
    testWidgets('Dépassement à ${spent ~/ 10} % en valeur positive', (
      tester,
    ) async {
      await tester.pumpWidget(scenario(spent));
      expect(find.text('Budget dépassé !'), findsOneWidget);
      expect(find.textContaining('mensuel de $amount MAD.'), findsOneWidget);
      expect(tester.widget<Icon>(error).color, AppTheme.errorColor);
      expect(warning, findsNothing);
    });
  }

  testWidgets('Solde du budget de 1800 MAD à 85 %', (tester) async {
    await tester.pumpWidget(scenario(1530, limit: 1800));
    expect(find.textContaining('270,00 MAD'), findsOneWidget);
  });

  testWidgets('Une alerte est annoncée comme région dynamique', (tester) async {
    await tester.pumpWidget(scenario(1200));
    expect(
      find.descendant(
        of: banner,
        matching: find.byWidgetPredicate(
          (widget) =>
              widget is Semantics && widget.properties.liveRegion == true,
        ),
      ),
      findsOneWidget,
    );
  });

  testWidgets('L’alerte disparaît quand les dépenses diminuent', (
    tester,
  ) async {
    await tester.pumpWidget(scenario(1200));
    expect(error, findsOneWidget);
    await tester.pumpWidget(scenario(799.99));
    expect(tester.getSize(banner).height, 0);
  });

  testWidgets('Grand dépassement avec centimes', (tester) async {
    await tester.pumpWidget(scenario(1234568890.25));
    expect(find.textContaining('1234567890,25 MAD'), findsOneWidget);
  });

  for (final scale in [1.0, 2.0]) {
    testWidgets('Écran 360 × 800 et texte à ${scale * 100} %', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(360, 800);
      addTearDown(tester.view.reset);
      for (final spent in [800.0, 1000.0, 1234568890.25]) {
        await tester.pumpWidget(scenario(spent, scale: scale));
        expect(tester.getSize(banner).height, greaterThan(0));
        expect(tester.takeException(), isNull);
      }
    });
  }

  testWidgets('Le Dashboard réagit aux Providers et au mois sélectionné', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 800);
    addTearDown(tester.view.reset);
    final now = DateTime.now();
    final expenses = ExpenseProvider();
    final budgets = BudgetProvider()..setLimit(monthKey(now), 1000);
    final expense = Expense(
      id: '1',
      date: now,
      description: 'Bus',
      category: 'Transport',
      amountMad: 850,
    );
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => expenses),
          ChangeNotifierProvider(create: (_) => budgets),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: const DashboardScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.getSize(banner).height, 0);
    expenses.add(expense);
    await tester.pumpAndSettle();
    await Scrollable.ensureVisible(tester.element(banner), alignment: 0.5);
    await tester.pumpAndSettle();
    expect(find.text('Attention !'), findsOneWidget);
    expect(
      tester.getBottomLeft(find.byType(BudgetProgressCard)).dy,
      lessThanOrEqualTo(tester.getTopLeft(banner).dy),
    );
    expenses.update(expense.copyWith(amountMad: 1200));
    await tester.pumpAndSettle();
    expect(find.text('Budget dépassé !'), findsOneWidget);
    budgets.setLimit(monthKey(now), 1200);
    await tester.pumpAndSettle();
    expect(find.text('Budget entièrement consommé'), findsOneWidget);
    await tester.scrollUntilVisible(find.byTooltip('Mois suivant'), -150);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Mois suivant'));
    await tester.pumpAndSettle();
    expect(tester.getSize(banner).height, 0);
    await tester.tap(find.byTooltip('Mois précédent'));
    await tester.pumpAndSettle();
    await Scrollable.ensureVisible(tester.element(banner), alignment: 0.5);
    await tester.pumpAndSettle();
    expect(find.text('Budget entièrement consommé'), findsOneWidget);
    expenses.delete(expense.id);
    await tester.pumpAndSettle();
    expect(tester.getSize(banner).height, 0);
    await tester.scrollUntilVisible(find.text('Dernières dépenses'), 100);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
