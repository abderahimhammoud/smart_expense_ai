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

  testWidgets(
    'Dashboard view follows the profile and keeps the selected month',
    (t) async {
      SharedPreferences.setMockInitialValues({});
      Future<void> start(String id) async {
        await t.pumpWidget(
          MultiProvider(
            key: UniqueKey(),
            providers: [
              ChangeNotifierProvider(
                create: (_) => ExpenseProvider(
                  userId: id,
                  initial: [entry],
                  repository: _Expenses(),
                ),
              ),
              ChangeNotifierProvider(
                create: (_) =>
                    BudgetProvider(userId: id, repository: _Budgets())
                      ..setLimit('2026-12', 500),
              ),
            ],
            child: MaterialApp(home: DashboardScreen(today: date)),
          ),
        );
        await t.pumpAndSettle();
      }

      Future<void> choose(String label) async {
        await t.tap(find.byTooltip('Vue du tableau de bord'));
        await t.pumpAndSettle();
        await t.tap(find.widgetWithText(CheckedPopupMenuItem<bool>, label));
        await t.pumpAndSettle();
      }

      final insights = find.text('Vos dépenses en bref');
      await start('a');
      expect(insights, findsOneWidget);
      await choose('Vue simple');
      expect(insights, findsNothing);
      expect(find.text('375,00 MAD'), findsOneWidget);
      expect(find.text('Bus'), findsOneWidget);
      expect(find.text('Budget mensuel'), findsNothing);
      await start('b');
      expect(insights, findsOneWidget);
      await start('a');
      expect(insights, findsNothing);
      await t.tap(find.byTooltip('Mois précédent'));
      await t.pumpAndSettle();
      await choose('Vue avancée');
      expect(find.text('novembre 2026'), findsOneWidget);
      await start('a');
      expect(insights, findsOneWidget);
    },
  );

  testWidgets('Advanced statistics open for the selected month', (t) async {
    await open(t, shell: true);
    final now = DateTime.now();
    final previous = DateTime(now.year, now.month - 1);
    expenses.add(entry.copyWith(id: 'previous', date: previous));
    await t.tap(find.byTooltip('Mois précédent'));
    await t.pumpAndSettle();
    final link = find.text('Catégories et tendances');
    await t.ensureVisible(link);
    await t.pumpAndSettle();
    await t.tap(link);
    await t.pumpAndSettle();
    expect(
      t.widget<StatsScreen>(find.byType(StatsScreen)).initialMonth,
      previous,
    );
  });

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
        expect(find.textContaining('MAD'), findsNothing);
        expect(find.text('••••'), findsNWidgets(4));
        budgets.setLimit('2026-12', 500);
        expenses.add(entry.copyWith(id: '3', amountMad: 50));
        await tester.pumpAndSettle();
        expect(
          find.descendant(of: summary, matching: find.textContaining('MAD')),
          findsNothing,
        );
        expect(find.textContaining('MAD'), findsNothing);
        expect(find.text('••••'), findsNWidgets(5));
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

  testWidgets('Edit a recent expense in place and keep the current dashboard', (
    t,
  ) async {
    await open(t);
    final row = find.text('Bus');
    await t.ensureVisible(row);
    await t.pumpAndSettle();
    await t.tap(row);
    await t.pumpAndSettle();
    expect(find.text('Modifier la dépense'), findsOneWidget);
    await t.enterText(find.byKey(const ValueKey('expense-amount')), '60');
    final save = find.text('Enregistrer les modifications');
    await t.ensureVisible(save);
    await t.pumpAndSettle();
    await t.tap(save);
    await t.pumpAndSettle();
    expect(expenses.all.singleWhere((e) => e.id == '1').amountMad, 60);
    expect(expenses.all, hasLength(2));
    expect(
      find.widgetWithText(FinancialOverviewCard, '40,00 MAD'),
      findsOneWidget,
    );
  });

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
    expect(find.widgetWithText(QuickActions, 'Ajouter'), findsNothing);
    await tester.tap(find.byTooltip('Ajouter une dépense'));
    await tester.pumpAndSettle();
    expect(find.byType(ExpensesFormScreen), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.widgetWithText(QuickActions, 'Budget'), findsNothing);
    await tester.tap(find.byTooltip('Budget'));
    await tester.pumpAndSettle();
    final edit = find.byIcon(Icons.edit_outlined);
    await tester.ensureVisible(edit);
    await tester.pumpAndSettle();
    await tester.tap(edit);
    await tester.pumpAndSettle();
    expect(find.textContaining('Budget de '), findsOneWidget);
    await tester.enterText(find.byType(TextFormField), '512');
    await tester.tap(find.text('Enregistrer'));
    await tester.pumpAndSettle();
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
      expect(
        t
            .widget<FinancialOverviewCard>(find.byType(FinancialOverviewCard))
            .simple,
        isTrue,
      );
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
