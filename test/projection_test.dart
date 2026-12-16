import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:smart_expense_ai/models/expense.dart';
import 'package:smart_expense_ai/providers/budget_provider.dart';
import 'package:smart_expense_ai/providers/expense_provider.dart';
import 'package:smart_expense_ai/screens/dashboard_screen.dart';
import 'package:smart_expense_ai/services/projection.dart';
import 'package:smart_expense_ai/theme/app_theme.dart';

void main() {
  group('projectedEndOfMonth', () {
    final today = DateTime(2026, 12, 15);
    for (final (name, date, key, spent, expected) in [
      ('mois en cours', today, '2026-12', 1500.0, 3100.0),
      ('mois passé', today, '2026-11', 1200.0, 1200.0),
      ('mois vide', today, '2026-12', 0.0, null),
      ('premier jour', DateTime(2026, 12, 1), '2026-12', 100.0, 3100.0),
      ('dernier jour', DateTime(2026, 12, 31), '2026-12', 1550.0, 1550.0),
      ('février', DateTime(2026, 2, 14), '2026-02', 700.0, 1400.0),
      ('année bissextile', DateTime(2024, 2, 10), '2024-02', 500.0, 1450.0),
      ('mois de 30 jours', DateTime(2026, 6, 15), '2026-06', 900.0, 1800.0),
      ('mois futur', DateTime(2026, 10, 5), '2026-11', 50.0, null),
      ('année précédente', DateTime(2027, 1, 4), '2026-12', 740.0, 740.0),
      ('année suivante', today, '2027-01', 30.0, null),
      ('mois passé vide', today, '2026-11', 0.0, null),
      ('montant négatif', today, '2026-12', -5.0, null),
      ('montant non numérique', today, '2026-12', double.nan, null),
      ('montant infini', today, '2026-11', double.infinity, null),
      ('résultat non fini', today, '2026-12', double.maxFinite, null),
    ]) {
      test(name, () {
        expect(
          projectedEndOfMonth(spent: spent, today: date, monthKey: key),
          expected,
        );
      });
    }

    test('conserve les décimales sans arrondir la moyenne', () {
      expect(
        projectedEndOfMonth(spent: 100.01, today: today, monthKey: '2026-12'),
        closeTo(206.68733333333333, 1e-10),
      );
    });

    for (final key in [
      '',
      '2026-00',
      '2026-13',
      '2026-1',
      'abcd-10',
      '2026-11-01',
    ]) {
      test('clé invalide « $key »', () {
        expect(
          projectedEndOfMonth(spent: 100, today: today, monthKey: key),
          isNull,
        );
      });
    }
  });

  group('Projection dans le Dashboard', () {
    final today = DateTime(2026, 12, 15);
    final expense = Expense(
      id: '1',
      description: 'Train',
      category: 'Transport',
      date: today,
      amountMad: 1500,
    );
    final forecast = find.textContaining('À ce rythme :');
    final card = find.ancestor(of: forecast, matching: find.byType(Card));
    final warning = find.descendant(
      of: card,
      matching: find.byIcon(Icons.warning_amber_rounded),
    );
    late BudgetProvider budgets;
    late ExpenseProvider expenses;

    Future<void> openDashboard(
      WidgetTester tester,
      List<Expense> entries, {
      double? limit,
      Size size = const Size(1440, 1000),
      double scale = 1,
    }) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = size;
      addTearDown(tester.view.reset);
      expenses = ExpenseProvider(initial: entries);
      budgets = BudgetProvider();
      if (limit != null) budgets.setLimit('2026-12', limit);
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider(create: (_) => expenses),
            ChangeNotifierProvider(create: (_) => budgets),
          ],
          child: MaterialApp(
            theme: AppTheme.light,
            home: Builder(
              builder: (context) => MediaQuery(
                data: MediaQuery.of(context)
                    .copyWith(textScaler: TextScaler.linear(scale)),
                child: DashboardScreen(today: today),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    for (final limit in <double?>[null, 4000, 3100, 3000]) {
      testWidgets('Projection de 3100 MAD avec limite $limit', (tester) async {
        await openDashboard(tester, [expense], limit: limit);
        expect(
          find.text('À ce rythme : 3100,00 MAD à la fin du mois'),
          findsOneWidget,
        );
        if (limit == 3000) {
          expect(warning, findsOneWidget);
          expect(
            tester.widget<Icon>(warning).semanticLabel,
            'Risque de dépassement du budget',
          );
        } else {
          expect(warning, findsNothing);
          expect(
            find.descendant(of: card, matching: find.byIcon(Icons.trending_up)),
            findsOneWidget,
          );
        }
      });
    }

    testWidgets('Ajout, modification, changement du budget et suppression', (
      tester,
    ) async {
      await openDashboard(tester, []);
      expect(forecast, findsNothing);
      expenses.add(expense);
      await tester.pumpAndSettle();
      expect(find.textContaining('À ce rythme : 3100,00 MAD'), findsOneWidget);
      budgets.setLimit('2026-12', 2000);
      await tester.pumpAndSettle();
      expect(warning, findsOneWidget);
      expenses.update(expense.copyWith(amountMad: 750));
      await tester.pumpAndSettle();
      expect(find.textContaining('À ce rythme : 1550,00 MAD'), findsOneWidget);
      expect(warning, findsNothing);
      expenses.delete(expense.id);
      await tester.pumpAndSettle();
      expect(forecast, findsNothing);
    });

    testWidgets('Total réel du mois passé et aucune carte pour un mois futur', (
      tester,
    ) async {
      await openDashboard(tester, [
        expense.copyWith(id: '2', date: DateTime(2026, 11, 5), amountMad: 1200),
        expense.copyWith(id: '3', date: DateTime(2027, 1, 5)),
      ]);
      await tester.tap(find.byTooltip('Mois précédent'));
      await tester.pumpAndSettle();
      expect(
        find.text('À ce rythme : 1200,00 MAD à la fin du mois'),
        findsOneWidget,
      );
      for (var i = 0; i < 2; i++) {
        await tester.tap(find.byTooltip('Mois suivant'));
        await tester.pumpAndSettle();
        expect(forecast, findsNothing);
      }
    });

    for (final (size, scale) in [
      (const Size(360, 800), 1.0),
      (const Size(320, 640), 2.0),
    ]) {
      testWidgets('Grand montant sur $size avec échelle $scale', (
        tester,
      ) async {
        await openDashboard(
          tester,
          [expense.copyWith(amountMad: 1500000000)],
          size: size,
          scale: scale,
        );
        await tester.scrollUntilVisible(forecast, 150);
        await tester.pumpAndSettle();
        expect(
          find.textContaining('À ce rythme : 3100000000,00 MAD'),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      });
    }
  });
}
