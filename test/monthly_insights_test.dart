import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:smart_expense_ai/models/expense.dart';
import 'package:smart_expense_ai/providers/budget_provider.dart';
import 'package:smart_expense_ai/providers/expense_provider.dart';
import 'package:smart_expense_ai/screens/insights_screen.dart';
import 'package:smart_expense_ai/screens/expenses_screen.dart';
import 'package:smart_expense_ai/services/monthly_insights.dart';
import 'package:smart_expense_ai/utils/formatters.dart';

void main() {
  final today = DateTime(2026, 1, 10);
  Expense entry(
    int offset,
    int day,
    double amount, {
    String category = 'Transport',
  }) => Expense(
    id: '$offset-$day-$amount',
    date: DateTime(2026, 1 + offset, day),
    description: 'Bus',
    amountMad: amount,
    category: category,
  );
  test('Matched days, missing months, outliers and remaining daily amount', () {
    final data = [
      entry(-3, 2, 1000),
      entry(-2, 5, 10),
      entry(-1, 1, 20),
      entry(-1, 28, 100),
      entry(-2, 17, 100),
      entry(0, 2, 15),
      entry(0, 3, 15),
      entry(0, 15, 999),
      entry(-4, 1, 9000),
    ];
    final item = MonthlyInsights(data, today, today, {}).categories.single;
    expect(item.baseline, 20);
    expect(item.delta, 10);
    expect(item.moreOften, isTrue);
    expect(item.moreExpensive, isFalse);
    expect(item.suggestedLimit, 120);
    expect(item.allowance, 4.09);
    expect(item.daysLeft, 22);
    final past = MonthlyInsights(
      data,
      today,
      DateTime(2026, 2),
      {},
    ).categories.single;
    expect(past.baseline, 120);
    expect(past.current.total, 1029);
    expect(past.allowance, isNull);
  });
  test(
    'Sparse data never produces a change claim. User limits take priority',
    () {
      final data = [
        entry(0, 2, 20),
        entry(-1, 1, 40),
        entry(0, 1, 5, category: 'Loisirs'),
      ];
      final insights = MonthlyInsights(data, today, today, {'Loisirs': 4});
      expect(insights.categories.first.category, 'Loisirs');
      expect(insights.categories.first.allowance, 0);
      expect(insights.categories.last.delta, isNull);
      expect(insights.categories.last.suggestedLimit, isNull);
      expect(
        MonthlyInsights(data, DateTime(2026, 3), today, {}).categories,
        isEmpty,
      );
    },
  );
  test('Two observed months use their midpoint and ignore missing months', () {
    final item = MonthlyInsights(
      [entry(-3, 1, 10), entry(-1, 1, 20), entry(0, 1, 25)],
      today,
      today,
      {},
    ).categories.single;
    expect(item.baseline, 15);
    expect(item.moreExpensive, isTrue);
    expect(item.suggestedLimit, isNull);
  });
  testWidgets(
    'The proposed limit requires confirmation and transactions use the selected category',
    (t) async {
      final now = DateTime.now();
      final month = DateTime(now.year, now.month);
      final data = ExpenseProvider(
        initial: [
          for (var i = 0; i < 3; i++)
            Expense(
              id: '$i',
              date: DateTime(now.year, now.month - i),
              description: 'Bus',
              category: 'Transport',
              amountMad: i == 0 ? 12 : 60,
            ),
          Expense(
            id: 'x',
            date: month,
            description: 'Pain',
            category: 'Alimentation',
            amountMad: 2,
          ),
        ],
      );
      final budgets = BudgetProvider();
      await t.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: data),
            ChangeNotifierProvider.value(value: budgets),
          ],
          child: MaterialApp(home: InsightsScreen(month: month, owner: null)),
        ),
      );
      Future<void> tap(String value) async {
        final f = find.text(value);
        await t.ensureVisible(f);
        await t.pumpAndSettle();
        await t.tap(f);
        await t.pumpAndSettle();
      }

      await tap('Transport');
      await tap('Définir un plafond');
      expect(find.text('60,00'), findsOneWidget);
      await tap('Annuler');
      expect(budgets.categoryLimits(monthKey(now)), isEmpty);
      await tap('Définir un plafond');
      await tap('Enregistrer');
      expect(budgets.categoryLimits(monthKey(now))['Transport'], 60);
      await tap('Alimentation');
      await tap('Voir les dépenses');
      final screen = t.widget<ExpensesScreen>(find.byType(ExpensesScreen));
      expect(screen.initialCategory, 'Alimentation');
      expect(screen.initialRange!.start, month);
      expect(find.text('Bus'), findsNothing);
    },
  );
}
