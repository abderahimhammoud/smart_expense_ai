import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:smart_expense_ai/models/expense.dart';
import 'package:smart_expense_ai/providers/budget_provider.dart';
import 'package:smart_expense_ai/providers/expense_provider.dart';
import 'package:smart_expense_ai/screens/home_shell.dart';
import 'package:smart_expense_ai/services/budget_calc.dart';
import 'package:smart_expense_ai/theme/app_theme.dart';
import 'package:smart_expense_ai/utils/formatters.dart';
import 'package:smart_expense_ai/widgets/category_limits.dart';
import 'package:smart_expense_ai/widgets/settings_budget_card.dart';

void main() {
  final now = DateTime.now();
  final key = monthKey(now);
  final previous = monthKey(DateTime(now.year, now.month - 1));
  late BudgetProvider budgets;
  late ExpenseProvider expenses;
  final bus = Expense(
    id: '1',
    category: 'Transport',
    description: 'Bus',
    amountMad: 90,
    date: now,
  );
  setUp(() {
    budgets = BudgetProvider()..setLimit(previous, 1500);
    expenses = ExpenseProvider(
      initial: [
        bus,
        bus.copyWith(id: 'old', date: DateTime(now.year, now.month - 1)),
      ],
    );
  });
  Future<void> open(WidgetTester t, {bool shell = false}) async {
    await t.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: budgets),
          ChangeNotifierProvider.value(value: expenses),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: shell
              ? const HomeShell()
              : const Scaffold(
                  body: SingleChildScrollView(child: SettingsBudgetCard()),
                ),
        ),
      ),
    );
    await t.pumpAndSettle();
  }

  Future<void> tap(WidgetTester t, Finder f) async {
    await t.ensureVisible(f);
    await t.pumpAndSettle();
    await t.tap(f);
    await t.pumpAndSettle();
  }

  testWidgets('Renewal is opt-in and saved with the monthly amount', (t) async {
    await open(t);
    await tap(t, find.text('Définir le budget'));
    await t.enterText(find.byType(TextFormField), '2500');
    await tap(t, find.text('Reconduction automatique'));
    expect(budgets.repeatMonthly, isFalse);
    await tap(t, find.text('Enregistrer'));
    expect(budgets.repeatMonthly, isTrue);
    await tap(t, find.text('Modifier le budget'));
    await tap(t, find.text('Reconduction automatique'));
    await tap(t, find.text('Annuler'));
    expect(budgets.repeatMonthly, isTrue);
  });
  testWidgets(
    'Goal creation, contribution, correction and deletion leave expenses untouched',
    (t) async {
      await open(t);
      await tap(t, find.text('Objectifs d’épargne'));
      await tap(t, find.text('Nouvel objectif'));
      final fields = find.byType(TextFormField);
      await t.enterText(fields.at(0), 'Vélo');
      await t.enterText(fields.at(1), '100');
      await t.enterText(fields.at(2), '99,75');
      await tap(t, find.text('Enregistrer'));
      expect(budgets.goals.single.saved, 9975);
      await tap(t, find.text('Ajouter une épargne'));
      await t.enterText(fields, '0,25');
      await tap(t, find.text('Ajouter'));
      expect(find.text('Objectif atteint'), findsOneWidget);
      await tap(t, find.byTooltip('Modifier l’objectif'));
      await t.enterText(fields.at(2), '80');
      await tap(t, find.text('Enregistrer'));
      expect(find.text('Reste · 20,00 MAD'), findsOneWidget);
      await tap(t, find.byTooltip('Modifier l’objectif'));
      await tap(t, find.text('Supprimer l’objectif'));
      await tap(t, find.text('Supprimer'));
      expect(budgets.goals, isEmpty);
      expect(budgets.all.single.limitMad, 1500);
      expect(expenses.all, hasLength(2));
    },
  );
  test('Seuils au centime près', () {
    for (final (value, alert) in [
      (79.99, BudgetAlert.none),
      (80.0, BudgetAlert.warning),
      (89.99, BudgetAlert.warning),
      (90.0, BudgetAlert.nearLimit),
      (100.0, BudgetAlert.reached),
      (100.01, BudgetAlert.exceeded),
    ]) {
      expect(BudgetCalc.calculate(limit: 100, spent: value).alert, alert);
    }
  });
  testWidgets(
    'Copier le mois précédent reste une proposition avant validation',
    (t) async {
      await open(t);
      await tap(t, find.text('Définir le budget'));
      await tap(t, find.text('Reprendre le montant du mois précédent'));
      expect(find.textContaining('1410,00 MAD'), findsOneWidget);
      expect(budgets.infoFor(key, 0).limit, isNull);
      await tap(t, find.text('Enregistrer'));
      expect(budgets.infoFor(key, 0).limit, 1500);
    },
  );
  testWidgets('Créer, modifier et supprimer un plafond indépendant', (t) async {
    await open(t);
    await tap(t, find.text('Plafonds par catégorie'));
    await tap(t, find.text('Transport'));
    await t.enterText(find.byType(TextFormField), '0,001');
    await tap(t, find.text('Enregistrer'));
    expect(budgets.categoryLimits(key), isEmpty);
    await t.enterText(find.byType(TextFormField), '100,00');
    await tap(t, find.text('Enregistrer'));
    expect(find.text('Plafond presque atteint · 90 %'), findsOneWidget);
    expect(budgets.categoryLimits(previous), isEmpty);
    await tap(t, find.text('Transport'));
    await t.enterText(find.byType(TextFormField), '80');
    await tap(t, find.text('Enregistrer'));
    expect(find.text('Plafond dépassé · 10,00 MAD'), findsOneWidget);
    await tap(t, find.text('Transport'));
    await tap(t, find.text('Supprimer le plafond'));
    await tap(t, find.text('Supprimer'));
    expect(budgets.categoryLimits(key), isEmpty);
    expect(expenses.all, hasLength(2));
  });
  testWidgets('Le tableau de bord masque les alertes et suit les corrections', (
    t,
  ) async {
    await budgets.setCategoryLimit(key, 'Transport', 100);
    await open(t, shell: true);
    expect(find.byType(CategoryAlerts), findsOneWidget);
    expect(find.textContaining('Plafond presque atteint'), findsOneWidget);
    await tap(t, find.byTooltip('Masquer les montants'));
    expect(find.byType(CategoryAlerts), findsNothing);
    await tap(t, find.byTooltip('Afficher les montants'));
    expenses.update(bus.copyWith(amountMad: 60));
    await t.pumpAndSettle();
    expect(find.textContaining('Plafond presque atteint'), findsNothing);
  });
}
