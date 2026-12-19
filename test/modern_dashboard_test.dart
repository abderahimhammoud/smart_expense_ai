import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smart_expense_ai/models/expense.dart';
import 'package:smart_expense_ai/models/budget.dart';
import 'package:smart_expense_ai/repositories/budget_repository.dart';
import 'package:smart_expense_ai/repositories/expense_repository.dart';
import 'package:smart_expense_ai/providers/budget_provider.dart';
import 'package:smart_expense_ai/providers/expense_provider.dart';
import 'package:smart_expense_ai/routes.dart';
import 'package:smart_expense_ai/screens/dashboard_screen.dart';
import 'package:smart_expense_ai/screens/expenses_form_screen.dart';
import 'package:smart_expense_ai/screens/expenses_screen.dart';
import 'package:smart_expense_ai/screens/home_shell.dart';
import 'package:smart_expense_ai/screens/stats_screen.dart';
import 'package:smart_expense_ai/theme/app_theme.dart';
import 'package:smart_expense_ai/widgets/financial_overview_card.dart';
import 'package:smart_expense_ai/widgets/quick_actions.dart';

class _Expenses extends ExpenseRepository {
  @override
  Future<void> add(String userId, Expense expense) async {}
}

class _Budgets extends BudgetRepository {
  @override
  Future<void> setBudget(String userId, Budget budget) async {}
}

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
        expect(
          find.text('50,00 MAD de plus que le mois dernier'),
          findsOneWidget,
        );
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
        expect(
          find.descendant(
            of: summary,
            matching: find.byType(LinearProgressIndicator),
          ),
          findsOneWidget,
        );
        expect(find.textContaining('Aujourd’hui'), findsOneWidget);
        await tester.tap(find.byTooltip('Mois précédent'));
        await tester.pumpAndSettle();
        expect(find.text('novembre 2026'), findsOneWidget);
        expect(find.textContaining('Aujourd’hui'), findsNothing);
        expect(find.text('Non défini'), findsNothing);
        expect(
          find.widgetWithText(FinancialOverviewCard, '75,00 MAD'),
          findsOneWidget,
        );
        expect(find.textContaining('que le mois dernier'), findsNothing);
      },
    );
  }

  testWidgets('Les raccourcis ouvrent les destinations réelles du HomeShell', (
    tester,
  ) async {
    await open(tester, shell: true);
    for (final (label, target) in [
      ('Dépenses', ExpensesScreen),
      ('Statistiques', StatsScreen),
    ]) {
      await tester.tap(find.byTooltip(label));
      await tester.pumpAndSettle();
      expect(find.byType(target), findsOneWidget);
      await tester.tap(find.byTooltip('Accueil'));
      await tester.pumpAndSettle();
    }
    for (final label in ['Ajouter', 'Budget']) {
      final text = find.descendant(
        of: find.byType(QuickActions),
        matching: find.text(label),
      );
      await tester.ensureVisible(text);
      await tester.pumpAndSettle();
      await tester.tap(text);
      await tester.pumpAndSettle();
      if (label == 'Ajouter') {
        expect(find.byType(ExpensesFormScreen), findsOneWidget);
        await tester.pageBack();
      } else {
        expect(find.textContaining('Budget de '), findsOneWidget);
        await tester.enterText(find.byType(TextFormField), '512');
        await tester.tap(find.text('Enregistrer'));
      }
      await tester.pumpAndSettle();
    }
    expect(
      find.widgetWithText(FinancialOverviewCard, '512,00 MAD'),
      findsOneWidget,
    );
  });

  testWidgets(
    'First steps are optional and remembered separately per profile',
    (t) async {
      SharedPreferences.setMockInitialValues({});
      Future<void> start(String id) async {
        await t.pumpWidget(
          MultiProvider(
            key: UniqueKey(),
            providers: [
              ChangeNotifierProvider(
                create: (_) =>
                    ExpenseProvider(userId: id, repository: _Expenses()),
              ),
              ChangeNotifierProvider(
                create: (_) =>
                    BudgetProvider(userId: id, repository: _Budgets()),
              ),
            ],
            child: MaterialApp(
              home: const HomeShell(),
              onGenerateRoute: onGenerateRoute,
            ),
          ),
        );
        await t.pumpAndSettle();
      }

      await start('local');
      await t.tap(find.text('Passer le guide'));
      await t.pumpAndSettle();
      await start('local');
      expect(find.text('Premiers pas'), findsNothing);
      await start('another');
      expect(find.text('Premiers pas'), findsOneWidget);
      await t.tap(find.text('Définir le budget'));
      await t.pumpAndSettle();
      await t.enterText(find.byType(TextFormField), '600');
      await t.tap(find.text('Enregistrer'));
      await t.pumpAndSettle();
      expect(find.text('Budget mensuel · 600,00 MAD'), findsOneWidget);
      await t.ensureVisible(find.text('Ajouter ma première dépense'));
      await t.pumpAndSettle();
      await t.tap(find.text('Ajouter ma première dépense'));
      await t.pumpAndSettle();
      expect(find.byType(ExpensesFormScreen), findsOneWidget);
      await t.pageBack();
      await t.pumpAndSettle();
      final provider = t
          .element(find.byType(DashboardScreen))
          .read<ExpenseProvider>();
      provider.add(entry.copyWith(date: DateTime.now()));
      await t.pumpAndSettle();
      expect(find.text('Premiers pas'), findsNothing);
      expect(find.text('Bus'), findsOneWidget);
    },
  );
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
