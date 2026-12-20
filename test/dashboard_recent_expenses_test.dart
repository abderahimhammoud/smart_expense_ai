import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:smart_expense_ai/data/sample_data.dart';
import 'package:smart_expense_ai/models/expense.dart';
import 'package:smart_expense_ai/providers/budget_provider.dart';
import 'package:smart_expense_ai/providers/expense_provider.dart';
import 'package:smart_expense_ai/screens/dashboard_screen.dart';
import 'package:smart_expense_ai/screens/expenses_screen.dart';
import 'package:smart_expense_ai/screens/home_shell.dart';
import 'package:smart_expense_ai/widgets/modern_bottom_nav.dart';
import 'package:smart_expense_ai/theme/app_theme.dart';
import 'package:smart_expense_ai/utils/formatters.dart';
import 'package:smart_expense_ai/widgets/empty_state.dart';
import 'package:smart_expense_ai/widgets/expense_tile.dart';

void main() {
  final now = DateTime.now();
  Expense item(int day, {int offset = 0}) => Expense(
    id: '$offset-$day',
    description: 'Trajet $day',
    category: 'Transport',
    amountMad: day + 0.25,
    date: DateTime(now.year, now.month + offset, day),
  );
  final tiles = find.byType(ExpenseTile);
  final seeAll = find.text('Voir tout');

  Future<ExpenseProvider> showDashboard(
    WidgetTester tester,
    List<Expense> data, {
    Size size = const Size(1000, 2000),
    double scale = 1,
    bool shell = false,
    VoidCallback? onSeeAll,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    addTearDown(tester.view.reset);
    final provider = ExpenseProvider(initial: data);
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => provider),
          ChangeNotifierProvider(create: (_) => BudgetProvider()),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: Builder(
            builder: (context) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: TextScaler.linear(scale)),
              child: shell
                  ? const HomeShell()
                  : DashboardScreen(onSeeAll: (_) => onSeeAll?.call()),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return provider;
  }

  List<Expense> visible(WidgetTester tester) => tester
      .widgetList<ExpenseTile>(tiles)
      .map((tile) => tile.expense)
      .toList();

  testWidgets('Mes dépenses permet de parcourir tout le jeu d’essai de M3', (
    tester,
  ) async {
    final data = sampleExpenses.toList();
    await showDashboard(tester, data, shell: true, size: const Size(360, 800));
    await tester.tap(find.text('Dépenses'));
    await tester.pumpAndSettle();
    final list = find.descendant(
      of: find.byType(ExpensesScreen),
      matching: find.byType(ListView),
    );
    expect(
      tester.widget<ListView>(list).childrenDelegate.estimatedChildCount,
      data.length,
    );
    final byDate = data.toList()..sort((a, b) => b.date.compareTo(a.date));
    expect(visible(tester).first, byDate.first);
    await tester.scrollUntilVisible(
      find.byWidgetPredicate(
        (w) => w is ExpenseTile && w.expense == byDate.last,
      ),
      400,
      scrollable: find.descendant(of: list, matching: find.byType(Scrollable)),
    );
    await tester.pumpAndSettle();
    expect(visible(tester).last, byDate.last);
  });

  testWidgets('À 360 × 800, un ajout rend Voir tout actif dans HomeShell', (
    tester,
  ) async {
    final provider = await showDashboard(
      tester,
      [],
      shell: true,
      size: const Size(360, 800),
    );
    provider.add(item(1));
    await tester.pump();
    await tester.scrollUntilVisible(
      seeAll,
      200,
      scrollable: find.descendant(
        of: find.byType(DashboardScreen),
        matching: find.byType(Scrollable),
      ),
    );
    await tester.pumpAndSettle();
    expect(visible(tester), [item(1)]);
    await tester.tap(seeAll);
    await tester.pumpAndSettle();
    expect(find.byType(ExpensesScreen), findsOneWidget);
    expect(
      tester
          .widget<ModernBottomNav>(find.byType(ModernBottomNav))
          .selectedIndex,
      1,
    );
    expect(visible(tester), [item(1)]);
  });

  testWidgets('Mois vide sans bouton ni dépense', (tester) async {
    await showDashboard(tester, []);
    expect(find.widgetWithIcon(EmptyState, Icons.receipt_long), findsOneWidget);
    expect(find.text('Aucune dépense pour ce mois.'), findsWidgets);
    expect(tiles, findsNothing);
    expect(seeAll, findsNothing);
  });

  for (final count in [1, 3, 5, 10]) {
    testWidgets('$count dépenses, cinq tuiles au maximum', (tester) async {
      final data = List.generate(count, (i) => item(i + 1));
      await showDashboard(tester, data);
      expect(visible(tester), data.reversed.take(5).toList());
      expect(seeAll, findsOneWidget);
    });
  }

  testWidgets('Dates décroissantes et identifiants croissants à date égale', (
    tester,
  ) async {
    final a = item(3).copyWith(id: 'a');
    final b = item(3).copyWith(id: 'b');
    await showDashboard(tester, [b, item(2), item(5), a]);
    expect(visible(tester), [item(5), a, b, item(2)]);
  });

  testWidgets('Le tri préserve les données du Provider', (tester) async {
    final data = [item(1), item(7), item(4)];
    final original = data.toList();
    final provider = await showDashboard(tester, data);
    expect(provider.all, original);
  });

  testWidgets('Un autre mois est exclu du classement', (tester) async {
    await showDashboard(tester, [
      item(9, offset: 1),
      item(1),
      item(8, offset: -1),
    ]);
    expect(visible(tester), [item(1)]);
  });

  testWidgets(
    'Le sélecteur change les dépenses et masque le bouton si nécessaire',
    (tester) async {
      await showDashboard(tester, [item(9, offset: 1), item(1)]);
      await tester.tap(find.byTooltip('Mois suivant'));
      await tester.pumpAndSettle();
      expect(visible(tester), [item(9, offset: 1)]);
      await tester.tap(find.byTooltip('Mois suivant'));
      await tester.pumpAndSettle();
      expect(seeAll, findsNothing);
    },
  );

  testWidgets('ExpenseTile affiche les détails et permet la modification', (
    tester,
  ) async {
    await showDashboard(tester, [item(2)]);
    expect(tester.widget<ExpenseTile>(tiles).onTap, isNotNull);
    expect(find.widgetWithText(ExpenseTile, 'Trajet 2'), findsOneWidget);
    expect(find.widgetWithText(ExpenseTile, '2,25 MAD'), findsOneWidget);
    expect(
      find.widgetWithText(
        ExpenseTile,
        '${formatDate(item(2).date)} • Transport',
      ),
      findsOneWidget,
    );
    expect(
      find.widgetWithIcon(ExpenseTile, Icons.directions_bus),
      findsOneWidget,
    );
  });

  testWidgets('Voir tout est accessible et déclenche une seule action', (
    tester,
  ) async {
    var calls = 0;
    await showDashboard(tester, [item(2)], onSeeAll: () => calls++);
    final button = find.ancestor(
      of: seeAll,
      matching: find.byWidgetPredicate((w) => w is TextButton),
    );
    expect(tester.getSize(button).height, greaterThanOrEqualTo(48));
    await tester.tap(seeAll);
    expect(calls, 1);
  });

  testWidgets('Voir tout change d’onglet et conserve le mois au retour', (
    tester,
  ) async {
    final previous = item(2, offset: -1);
    final provider = await showDashboard(tester, [
      previous,
      item(3),
    ], shell: true);
    await tester.tap(find.byTooltip('Mois précédent'));
    await tester.pumpAndSettle();
    await tester.tap(seeAll);
    await tester.pumpAndSettle();
    expect(find.byType(ExpensesScreen), findsOneWidget);
    expect(find.byType(HomeShell), findsOneWidget);
    expect(
      tester
          .widget<ModernBottomNav>(find.byType(ModernBottomNav))
          .selectedIndex,
      1,
    );
    expect(find.byType(FloatingActionButton), findsOneWidget);
    expect(visible(tester), [previous]);
    provider.update(previous.copyWith(description: 'Billet modifié'));
    await tester.tap(find.text('Accueil'));
    await tester.pumpAndSettle();
    expect(find.text('Billet modifié'), findsOneWidget);
    expect(tiles, findsOneWidget);
    expect(find.byType(FloatingActionButton), findsOneWidget);
  });

  testWidgets('Un ajout remplace la dépense la plus ancienne', (tester) async {
    final provider = await showDashboard(tester, [
      for (int i = 1; i <= 5; i++) item(i),
    ]);
    provider.add(item(6));
    await tester.pumpAndSettle();
    expect(visible(tester), [for (int i = 6; i >= 2; i--) item(i)]);
  });

  testWidgets('Suppression de la dernière dépense', (tester) async {
    final provider = await showDashboard(tester, [item(1)]);
    provider.delete(item(1).id);
    await tester.pumpAndSettle();
    expect(tiles, findsNothing);
    expect(seeAll, findsNothing);
  });

  testWidgets('Une date modifiée déplace la dépense vers un autre mois', (
    tester,
  ) async {
    final provider = await showDashboard(tester, [item(1), item(2)]);
    provider.update(item(2).copyWith(date: item(1, offset: 1).date));
    await tester.pumpAndSettle();
    expect(visible(tester), [item(1)]);
  });

  for (final (size, scale) in [
    (const Size(320, 640), 1.0),
    (const Size(360, 800), 1.0),
    (const Size(320, 640), 2.0),
    (const Size(1440, 900), 1.0),
  ]) {
    testWidgets('Contenu long sur $size, échelle $scale', (tester) async {
      final expense = item(3).copyWith(
        description: 'Trajet avec correspondance en centre-ville ' * 4,
        category: 'Transport et déplacements professionnels',
        amountMad: 1234567890.99,
      );
      await showDashboard(tester, [expense], size: size, scale: scale);
      final vertical = find.byWidgetPredicate(
        (widget) =>
            widget is Scrollable && widget.axisDirection == AxisDirection.down,
      );
      await tester.scrollUntilVisible(seeAll, 200, scrollable: vertical);
      await tester.pumpAndSettle();
      expect(seeAll.hitTestable(), findsOneWidget);
      await tester.scrollUntilVisible(tiles, 150, scrollable: vertical);
      await tester.pumpAndSettle();
      expect(
        find.widgetWithText(ExpenseTile, expense.description),
        findsOneWidget,
      );
      final amount = find.descendant(
        of: tiles,
        matching: find.text('1234567890,99 MAD'),
      );
      expect(amount, findsOneWidget);
      await tester.ensureVisible(amount);
      await tester.pumpAndSettle();
      expect(amount.hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
