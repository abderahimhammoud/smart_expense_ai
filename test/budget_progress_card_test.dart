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
import 'package:smart_expense_ai/widgets/budget_progress_card.dart';

void main() {
  Widget card(
    double spent, {
    double? limit = 1000,
    VoidCallback? onSetBudget,
    double scale = 1,
  }) {
    return MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(
        body: MediaQuery(
          data: MediaQueryData(textScaler: TextScaler.linear(scale)),
          child: ListView(
            padding: const EdgeInsets.all(kSpace16),
            children: [
              BudgetProgressCard(
                budgetInfo: BudgetCalc.calculate(limit: limit, spent: spent),
                onSetBudget: onSetBudget,
              ),
            ],
          ),
        ),
      ),
    );
  }

  LinearProgressIndicator bar(WidgetTester tester) => tester.widget(
    find.descendant(
      of: find.byType(BudgetProgressCard),
      matching: find.byType(LinearProgressIndicator),
    ),
  );

  for (final (spent, percent, value, color, message) in [
    (0.0, '0 %', 0.0, AppTheme.successColor, 'Budget maîtrisé'),
    (500.0, '50 %', 0.5, AppTheme.successColor, 'Budget maîtrisé'),
    (799.9, '79,99 %', 0.7999, AppTheme.successColor, 'Budget maîtrisé'),
    (800.0, '80 %', 0.8, AppTheme.warningColor, 'Attention au budget'),
    (1000.0, '100 %', 1.0, AppTheme.warningColor, 'Attention au budget'),
    (1200.0, '120 %', 1.0, AppTheme.errorColor, 'Budget dépassé'),
  ]) {
    testWidgets('Consommation de $percent avec le statut $message', (
      tester,
    ) async {
      await tester.pumpWidget(card(spent));
      await tester.pumpAndSettle();
      expect(find.text('Progression du budget'), findsOneWidget);
      expect(find.text(percent), findsOneWidget);
      expect(find.text(message), findsOneWidget);
      expect(find.text(formatMad(spent)), findsWidgets);
      expect(find.text(formatMad(1000)), findsWidgets);
      expect(bar(tester).color, color);
      expect(bar(tester).value, closeTo(value, 0.000001));
      expect(
        find.bySemanticsLabel('Budget consommé à $percent'),
        findsOneWidget,
      );
    });
  }

  testWidgets('Sans budget, seules les dépenses sont chiffrées', (
    tester,
  ) async {
    await tester.pumpWidget(card(40, limit: null));
    expect(find.text('Aucun budget défini pour ce mois.'), findsOneWidget);
    expect(find.text('40,00 MAD'), findsOneWidget);
    expect(find.byType(LinearProgressIndicator), findsNothing);
    expect(find.textContaining('%'), findsNothing);
    expect(find.byType(OutlinedButton), findsNothing);
  });

  testWidgets('Le bouton facultatif appelle onSetBudget', (tester) async {
    var calls = 0;
    await tester.pumpWidget(card(0, limit: null, onSetBudget: () => calls++));
    await tester.tap(find.text('Définir un budget'));
    expect(calls, 1);
  });

  testWidgets('La barre évolue du solde positif au dépassement', (
    tester,
  ) async {
    await tester.pumpWidget(card(180, limit: 500));
    await tester.pumpAndSettle();
    expect(find.text('Reste 320 MAD'), findsOneWidget);
    await tester.pumpWidget(card(545, limit: 500));
    await tester.pump(const Duration(milliseconds: 100));
    expect(bar(tester).value, inExclusiveRange(0.36, 1));
    await tester.pumpAndSettle();
    expect(bar(tester).value, 1);
    expect(find.text('Dépassement de 45 MAD'), findsOneWidget);
  });

  testWidgets('Grands montants sur 360 × 800 avec texte doublé', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 800);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(card(1234567890.25, limit: 1000000000, scale: 2));
    await tester.pumpAndSettle();
    expect(find.text('1234567890,25 MAD'), findsOneWidget);
    expect(find.text('1000000000,00 MAD'), findsOneWidget);
    expect(find.text('Budget dépassé'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Le tableau de bord suit les dépenses, le budget et le mois', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 800);
    addTearDown(tester.view.reset);
    final now = DateTime.now();
    final budgets = BudgetProvider()..setLimit(monthKey(now), 1000);
    final expenses = ExpenseProvider();
    final expense = Expense(
      id: '1',
      description: 'Bus',
      amountMad: 500,
      date: now,
      category: 'Transport',
    );
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => budgets),
          ChangeNotifierProvider(create: (_) => expenses),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: const DashboardScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('0 %'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('Budget restant')).dy,
      lessThan(tester.getTopLeft(find.byType(BudgetProgressCard)).dy),
    );
    expenses.add(expense);
    await tester.pumpAndSettle();
    expect(bar(tester).value, 0.5);
    expenses.update(expense.copyWith(amountMad: 800));
    await tester.pumpAndSettle();
    expect(bar(tester).value, 0.8);
    budgets.setLimit(monthKey(now), 400);
    await tester.pumpAndSettle();
    expect(find.text('200 %'), findsOneWidget);
    await tester.tap(find.byTooltip('Mois suivant'));
    await tester.pumpAndSettle();
    expect(find.text('Aucun budget défini pour ce mois.'), findsOneWidget);
    await tester.tap(find.byTooltip('Mois précédent'));
    await tester.pumpAndSettle();
    expect(find.text('200 %'), findsOneWidget);
    expenses.delete(expense.id);
    await tester.pumpAndSettle();
    expect(bar(tester).value, 0);
    final categories = find.text('Catégories principales');
    await tester.scrollUntilVisible(categories, 100);
    await tester.pumpAndSettle();
    expect(
      tester.getTopLeft(find.byType(BudgetProgressCard)).dy,
      lessThan(tester.getTopLeft(categories).dy),
    );
    expect(tester.takeException(), isNull);
  });
}
