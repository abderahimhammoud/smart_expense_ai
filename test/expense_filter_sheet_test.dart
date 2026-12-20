import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:smart_expense_ai/models/expense.dart';
import 'package:smart_expense_ai/providers/expense_provider.dart';
import 'package:smart_expense_ai/screens/expenses_screen.dart';
import 'package:smart_expense_ai/theme/app_theme.dart';
import 'package:smart_expense_ai/utils/expense_filters.dart';
import 'package:smart_expense_ai/widgets/expense_filter_sheet.dart';
import 'package:smart_expense_ai/widgets/expense_tile.dart';
import 'package:smart_expense_ai/widgets/filter_bar.dart';

void main() {
  final now = DateTime.now();
  final taxi = Expense(
    id: '1',
    description: 'Taxi',
    amountMad: 28.5,
    category: 'Transport',
    date: now,
  );
  final items = [
    taxi,
    taxi.copyWith(id: '2', description: 'Taxi retour', amountMad: 15),
    taxi.copyWith(
      id: '3',
      description: 'Repas',
      category: 'Alimentation',
      amountMad: 40,
      date: DateTime(now.year, now.month - 1, 2),
    ),
  ];
  final sheet = find.byType(ExpenseFilterSheet);
  Finder option(String text) =>
      find.descendant(of: sheet, matching: find.text(text));
  Finder field(String label) => find.widgetWithText(TextField, label);
  Future<void> open(WidgetTester t) async {
    await t.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => ExpenseProvider(initial: items),
        child: MaterialApp(theme: AppTheme.light, home: const ExpensesScreen()),
      ),
    );
    await t.pumpAndSettle();
  }

  Future<void> tap(WidgetTester t, Finder target) async {
    await t.pumpAndSettle();
    await t.ensureVisible(target);
    await t.pumpAndSettle();
    await t.tap(target);
    await t.pumpAndSettle();
  }

  test('Plage inclusive, jour complet et tri global', () {
    final filters = ExpenseFilters()
      ..minimum = 15
      ..maximum = 28.5
      ..sort = SortOrder.amountAsc
      ..query = ' TAXI '
      ..range = DateTimeRange(
        start: DateUtils.dateOnly(now),
        end: DateUtils.dateOnly(now),
      );
    expect(filters.results(items).map((e) => e.id), ['2', '1']);
    expect(items.first, taxi);
  });
  testWidgets(
    'Combiner recherche, catégorie, période et montant puis tout réinitialiser',
    (t) async {
      await open(t);
      await t.enterText(find.byType(TextField), 'tAxI');
      await tap(t, find.byTooltip('Filtres et tri'));
      await tap(t, option('Transport'));
      await tap(t, option('Mois courant'));
      await t.enterText(field('Minimum'), '28,50');
      await t.enterText(field('Maximum'), '30');
      await t.pumpAndSettle();
      expect(option('1 résultat'), findsOneWidget);
      await tap(t, option('Appliquer les filtres'));
      expect(find.text('1 transaction'), findsOneWidget);
      expect(find.text('Taxi retour'), findsNothing);
      expect(find.text('Taxi'), findsOneWidget);
      await tap(t, find.text('Réinitialiser'));
      expect(find.text('3 transactions'), findsOneWidget);
      expect(find.text('83,50 MAD'), findsOneWidget);
    },
  );
  testWidgets('Refuser les montants négatifs, non numériques et inversés', (
    t,
  ) async {
    await open(t);
    await tap(t, find.byTooltip('Filtres et tri'));
    await t.enterText(field('Maximum'), '12');
    for (final value in ['-1', 'abc', 'NaN', '12,345', '13']) {
      await t.enterText(field('Minimum'), value);
      await t.pumpAndSettle();
      expect(
        t.widget<FilledButton>(find.byType(FilledButton)).onPressed,
        isNull,
      );
    }
    await tap(t, option('Réinitialiser'));
    expect(option('3 résultats'), findsOneWidget);
    await tap(t, option('Mois précédent'));
    expect(option('1 résultat'), findsOneWidget);
    await tap(t, find.byTooltip('Fermer'));
    expect(find.text('3 transactions'), findsOneWidget);
  });
  testWidgets('Tri par montant sans groupes de dates', (t) async {
    await open(t);
    for (final (sort, id) in [
      ('Montant décroissant', '3'),
      ('Montant croissant', '2'),
    ]) {
      await tap(t, find.byTooltip('Filtres et tri'));
      await tap(t, option(sort));
      await tap(t, option('Appliquer les filtres'));
      expect(find.text("Aujourd'hui"), findsNothing);
      expect(
        t.widget<ExpenseTile>(find.byType(ExpenseTile).first).expense.id,
        id,
      );
    }
  });
  testWidgets('Une plage personnalisée annulée conserve la sélection', (
    t,
  ) async {
    await open(t);
    await tap(t, find.text('Toutes les dates'));
    await tap(t, find.text('Mois courant'));
    await tap(t, find.byTooltip('Filtres et tri'));
    await tap(t, option('Personnalisé'));
    expect(find.byType(DateRangePickerDialog), findsOneWidget);
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    await tap(t, option('Appliquer les filtres'));
    expect(find.text('2 transactions'), findsOneWidget);
  });
}
