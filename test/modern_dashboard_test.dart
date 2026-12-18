import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:smart_expense_ai/models/expense.dart';
import 'package:smart_expense_ai/providers/budget_provider.dart';
import 'package:smart_expense_ai/providers/expense_provider.dart';
import 'package:smart_expense_ai/routes.dart';
import 'package:smart_expense_ai/screens/dashboard_screen.dart';
import 'package:smart_expense_ai/screens/expenses_form_screen.dart';
import 'package:smart_expense_ai/screens/expenses_screen.dart';
import 'package:smart_expense_ai/screens/home_shell.dart';
import 'package:smart_expense_ai/screens/settings_screen.dart';
import 'package:smart_expense_ai/screens/stats_screen.dart';
import 'package:smart_expense_ai/theme/app_theme.dart';
import 'package:smart_expense_ai/widgets/financial_overview_card.dart';
import 'package:smart_expense_ai/widgets/quick_actions.dart';

void main() {
  final date = DateTime(2026, 12, 15);
  final entry = Expense(
    id: '1',
    date: date,
    category: 'Transport',
    description: 'Bus',
    amountMad: 125,
  );
  late ExpenseProvider expenses;
  late BudgetProvider budgets;
  Future<void> open(
    WidgetTester tester, {
    bool shell = false,
    ThemeData? theme,
  }) async {
    expenses = ExpenseProvider(
      initial: [
        entry,
        entry.copyWith(id: '2', date: DateTime(2026, 11, 10), amountMad: 75),
      ],
    );
    budgets = BudgetProvider()..setLimit('2026-12', 100);
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => expenses),
          ChangeNotifierProvider(create: (_) => budgets),
        ],
        child: MaterialApp(
          theme: theme ?? AppTheme.light,
          onGenerateRoute: onGenerateRoute,
          home: shell ? const HomeShell() : DashboardScreen(today: date),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  for (final theme in [AppTheme.light, AppTheme.dark]) {
    testWidgets(
      'Le résumé masque les montants et suit le budget en mode ${theme.brightness}',
      (tester) async {
        await open(tester, theme: theme);
        final summary = find.byType(FinancialOverviewCard);
        expect(
          find.widgetWithText(FinancialOverviewCard, '-25,00 MAD'),
          findsOneWidget,
        );
        expect(find.text('125 %'), findsOneWidget);
        expect(find.text('Écart · 50,00 MAD'), findsOneWidget);
        await tester.tap(find.byTooltip('Masquer les montants'));
        await tester.pumpAndSettle();
        expect(
          find.descendant(of: summary, matching: find.textContaining('MAD')),
          findsNothing,
        );
        budgets.setLimit('2026-12', 500);
        expenses.add(entry.copyWith(id: '3', amountMad: 50));
        await tester.pumpAndSettle();
        expect(
          find.descendant(of: summary, matching: find.textContaining('MAD')),
          findsNothing,
        );
        await tester.tap(find.byTooltip('Afficher les montants'));
        await tester.pumpAndSettle();
        expect(
          find.widgetWithText(FinancialOverviewCard, '325,00 MAD'),
          findsOneWidget,
        );
        expect(find.text('35 %'), findsOneWidget);
        await tester.tap(find.byTooltip('Mois précédent'));
        await tester.pumpAndSettle();
        expect(find.text('novembre 2026'), findsOneWidget);
        expect(find.text('Non défini'), findsNWidgets(2));
        expect(find.textContaining('Écart'), findsNothing);
      },
    );
  }

  testWidgets('Les raccourcis ouvrent les destinations réelles du HomeShell', (
    tester,
  ) async {
    await open(tester, shell: true);
    for (final (label, target) in [
      ('Ajouter', ExpensesFormScreen),
      ('Liste', ExpensesScreen),
      ('Stats', StatsScreen),
      ('Budget', SettingsScreen),
    ]) {
      final button = find.widgetWithText(QuickActions, label);
      final text = find.descendant(of: button, matching: find.text(label));
      await tester.ensureVisible(text);
      await tester.pumpAndSettle();
      await tester.tap(text);
      await tester.pumpAndSettle();
      expect(find.byType(target), findsOneWidget);
      if (label == 'Ajouter') {
        await tester.pageBack();
      } else {
        await tester.tap(find.byTooltip('Accueil'));
      }
      await tester.pumpAndSettle();
    }
  });
  testWidgets('Le passage à deux colonnes conserve le masquage', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 800);
    addTearDown(tester.view.reset);
    await open(tester);
    await tester.tap(find.byTooltip('Masquer les montants'));
    await tester.pumpAndSettle();
    tester.view.physicalSize = const Size(1280, 800);
    await tester.pumpAndSettle();
    expect(find.byTooltip('Afficher les montants'), findsOneWidget);
    expect(
      find.widgetWithText(FinancialOverviewCard, '-25,00 MAD'),
      findsNothing,
    );
  });
}
