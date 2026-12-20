import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:smart_expense_ai/models/expense.dart';
import 'package:smart_expense_ai/providers/budget_provider.dart';
import 'package:smart_expense_ai/providers/expense_provider.dart';
import 'package:smart_expense_ai/screens/expenses_form_screen.dart';
import 'package:smart_expense_ai/screens/expenses_screen.dart';
import 'package:smart_expense_ai/screens/home_shell.dart';
import 'package:smart_expense_ai/theme/app_theme.dart';
import 'package:smart_expense_ai/widgets/expense_tile.dart';
import 'package:smart_expense_ai/widgets/financial_overview_card.dart';
import 'package:smart_expense_ai/widgets/expense_details_sheet.dart';

void main() {
  final now = DateTime.now();
  final taxi = Expense(
    id: '1',
    description: 'Taxi',
    amountMad: 32,
    category: 'Transport',
    date: now,
  );
  late ExpenseProvider provider;
  Future<void> open(
    WidgetTester t, {
    ThemeData? theme,
    bool shell = false,
    List<Expense>? items,
  }) async {
    provider = ExpenseProvider(initial: items ?? [taxi]);
    await t.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: provider),
          ChangeNotifierProvider(create: (_) => BudgetProvider()),
        ],
        child: MaterialApp(
          theme: theme ?? AppTheme.light,
          home: shell ? const HomeShell() : const ExpensesScreen(),
        ),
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

  testWidgets('Changer de mois conserve la recherche et le total filtré', (
    t,
  ) async {
    await open(
      t,
      items: [
        taxi,
        taxi.copyWith(
          id: '2',
          date: DateTime(now.year, now.month - 1, 5),
          description: 'Taxi gare',
          amountMad: 18,
        ),
        taxi.copyWith(
          id: '3',
          date: DateTime(now.year, now.month - 1, 7),
          description: 'Bus',
        ),
      ],
    );
    await t.enterText(find.byType(TextField), 'taxi');
    await t.pumpAndSettle();
    await tap(t, find.byTooltip('Mois précédent'));
    expect(find.text('Taxi gare'), findsOneWidget);
    expect(find.text('18,00 MAD'), findsWidgets);
    expect(find.text('1 transaction'), findsOneWidget);
    await tap(t, find.byTooltip('Mois suivant'));
    expect(find.text('Taxi gare'), findsNothing);
    expect(find.text('Taxi'), findsOneWidget);
    await tap(t, find.byTooltip('Période'));
    await tap(t, find.text('Toutes les dates'));
    expect(find.text('2 transactions'), findsOneWidget);
  });

  testWidgets('Glisser pour modifier conserve la ligne au retour', (t) async {
    await open(t);
    await t.drag(find.text('Taxi'), const Offset(550, 0));
    await t.pumpAndSettle();
    expect(
      t.widget<ExpensesFormScreen>(find.byType(ExpensesFormScreen)).expense,
      taxi,
    );
    await t.pageBack();
    await t.pumpAndSettle();
    expect(find.text('Taxi'), findsOneWidget);
    expect(provider.all, [taxi]);
  });

  for (final theme in [AppTheme.light, AppTheme.dark]) {
    testWidgets('Groupes, total et recherche en mode ${theme.brightness}', (
      t,
    ) async {
      await open(
        t,
        theme: theme,
        items: [
          taxi,
          taxi.copyWith(id: '2', description: 'Bus', amountMad: 5),
          taxi.copyWith(
            id: '3',
            description: 'Fruit',
            date: DateTime(now.year, now.month, now.day - 1),
            category: 'Alimentation',
            amountMad: 15,
          ),
        ],
      );
      expect(find.text("Aujourd'hui"), findsOneWidget);
      expect(find.text('Hier'), findsOneWidget);
      expect(find.text('37,00 MAD'), findsOneWidget);
      expect(find.text('52,00 MAD'), findsOneWidget);
      await t.enterText(find.byType(TextField), 'bUS');
      await t.pumpAndSettle();
      expect(find.text('1 transaction'), findsOneWidget);
      expect(t.widget<ExpenseTile>(find.byType(ExpenseTile)).expense.id, '2');
      await tap(t, find.byTooltip('Effacer la recherche'));
      await tap(t, find.widgetWithText(FilterChip, 'Transport'));
      expect(find.text('2 transactions'), findsOneWidget);
      expect(find.text('Hier'), findsNothing);
    });
  }
  testWidgets(
    'Les détails donnent accès au formulaire et au montant actualisé',
    (t) async {
      await open(t);
      await tap(t, find.byTooltip('Détails de Taxi'));
      expect(find.byType(ExpenseDetailsSheet), findsOneWidget);
      await tap(t, find.text('Modifier'));
      expect(
        t.widget<ExpensesFormScreen>(find.byType(ExpensesFormScreen)).expense,
        taxi,
      );
      await t.enterText(find.byKey(const ValueKey('expense-amount')), '62');
      await tap(t, find.textContaining('Enregistrer').last);
      expect(provider.all.single.amountMad, 62);
      expect(find.text('62,00 MAD'), findsWidgets);
    },
  );
  testWidgets(
    'Fermer ou refuser conserve la dépense, confirmer actualise le Dashboard',
    (t) async {
      await open(t, shell: true);
      await tap(t, find.byTooltip('Dépenses'));
      await tap(t, find.byTooltip('Détails de Taxi'));
      await tap(t, find.byTooltip('Fermer'));
      expect(provider.all, [taxi]);
      for (final answer in ['Non', 'Oui']) {
        await tap(t, find.byTooltip('Détails de Taxi'));
        await tap(t, find.text('Supprimer'));
        expect(provider.all, [taxi]);
        await tap(t, find.text(answer));
      }
      expect(provider.all, isEmpty);
      // Le résumé défile avec la liste en paysage.
      await t.drag(find.byType(ExpensesScreen), const Offset(0, 500));
      await t.pumpAndSettle();
      expect(find.text('0 transaction').hitTestable(), findsOneWidget);
      expect(find.text('0,00 MAD').hitTestable(), findsOneWidget);
      await tap(t, find.byTooltip('Accueil'));
      expect(
        find.widgetWithText(FinancialOverviewCard, '0,00 MAD'),
        findsOneWidget,
      );
    },
  );
  testWidgets('Deux états vides et action d’ajout', (t) async {
    await open(t, items: []);
    await tap(t, find.text('Ajouter une dépense'));
    expect(find.byType(ExpensesFormScreen), findsOneWidget);
    await t.pageBack();
    await t.pumpAndSettle();
    provider.add(taxi);
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField), 'absent');
    await tap(t, find.text('Réinitialiser les filtres'));
    expect(find.text('Taxi'), findsOneWidget);
  });
  testWidgets('Navigation clavier vers les filtres, fermeture avec Échap', (
    t,
  ) async {
    await open(t, shell: true);
    await tap(t, find.byTooltip('Dépenses'));
    await t.sendKeyEvent(LogicalKeyboardKey.tab);
    await t.pumpAndSettle();
    await t.sendKeyEvent(LogicalKeyboardKey.enter);
    await t.pumpAndSettle();
    expect(find.text('Appliquer les filtres'), findsOneWidget);
    await t.sendKeyEvent(LogicalKeyboardKey.escape);
    await t.pumpAndSettle();
    expect(find.text('Appliquer les filtres'), findsNothing);
  });
  testWidgets('Petit écran, texte agrandi, grand montant et clavier ouvert', (
    t,
  ) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(320, 640);
    addTearDown(t.view.reset);
    t.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    await open(t, items: [taxi.copyWith(amountMad: 1234567890.99)]);
    expect(find.text('1234567890,99 MAD'), findsWidgets);
    await tap(t, find.byTooltip('Filtres et tri'));
    final min = find.widgetWithText(TextField, 'Minimum');
    await t.ensureVisible(min);
    await t.enterText(min, '25');
    t.view.viewInsets = const FakeViewPadding(bottom: 260);
    await t.pumpAndSettle();
    await tap(t, find.text('Appliquer les filtres'));
    expect(find.text('1 transaction'), findsOneWidget);
    expect(t.takeException(), isNull);
  });
}
