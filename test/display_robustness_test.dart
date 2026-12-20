import 'dart:math' as math;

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
import 'package:smart_expense_ai/widgets/modern_bottom_nav.dart';
import 'package:smart_expense_ai/screens/budget_screen.dart';
import 'package:smart_expense_ai/screens/stats_screen.dart';
import 'package:smart_expense_ai/theme/app_theme.dart';
import 'package:smart_expense_ai/utils/formatters.dart';
import 'package:smart_expense_ai/widgets/budget_alert_banner.dart';
import 'package:smart_expense_ai/widgets/budget_progress_card.dart';
import 'package:smart_expense_ai/widgets/empty_state.dart';
import 'package:smart_expense_ai/widgets/expense_tile.dart';

const displays = [
  (Size(360, 640), 1.0),
  (Size(430, 932), 1.0),
  (Size(800, 360), 1.5),
  (Size(320, 640), 1.0),
  (Size(360, 640), 1.5),
  (Size(932, 430), 1.0),
];

final today = DateTime.now();
Expense entry(int i, {double amount = 25, bool long = false}) => Expense(
  id: '$i',
  description: long ? 'Correspondance et transport en commun ' * 4 : 'Bus $i',
  category: 'Communication',
  date: DateTime(today.year, today.month, 1, i),
  amountMad: amount,
);

Future<ExpenseProvider> openApp(
  WidgetTester tester,
  Widget screen,
  Size size,
  double scale,
  List<Expense> entries, {
  double? limit,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  tester.platformDispatcher.textScaleFactorTestValue = scale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  final expenses = ExpenseProvider(initial: entries);
  final budgets = BudgetProvider();
  if (limit != null) budgets.setLimit(monthKey(today), limit);
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => expenses),
        ChangeNotifierProvider(create: (_) => budgets),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        home: screen,
        // Test HomeShell's route independently of the M3 dropdown (issue #103).
        routes: {
          Routes.form: (context) => const Scaffold(body: Text('Route ajout')),
        },
      ),
    ),
  );
  await tester.pumpAndSettle();
  expect(tester.takeException(), isNull);
  return expenses;
}

// Walk the viewport so lazily built rows also undergo layout.
Future<void> walk(WidgetTester tester, {bool back = false}) async {
  final vertical = find.byWidgetPredicate(
    (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
  );
  final position = tester.state<ScrollableState>(vertical.first).position;
  for (var i = 0; i < 100; i++) {
    final remaining = back ? position.extentBefore : position.extentAfter;
    if (remaining < .1) return;
    final step = math.min(position.viewportDimension * .75, remaining);
    position.jumpTo(position.pixels + (back ? -step : step));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  }
  fail('Fin du défilement inaccessible');
}

void main() {
  for (final (size, scale) in displays) {
    group('$size × $scale', () {
      testWidgets('Dashboard, descriptions longues et montants élevés', (
        tester,
      ) async {
        await openApp(tester, DashboardScreen(onSeeAll: (_) {}), size, scale, [
          entry(1),
          entry(2, long: true, amount: 1234567890.25),
        ], limit: 100);
        await walk(tester);
        expect(find.text('Bus 1'), findsOneWidget);
        await walk(tester, back: true);
        expect(find.byTooltip('Mois suivant'), findsOneWidget);
      });

      testWidgets('HomeShell, dernière dépense, Voir tout et retour', (
        tester,
      ) async {
        await openApp(tester, const HomeShell(), size, scale, [
          for (int i = 1; i <= 6; i++) entry(i),
        ], limit: 130);
        if (size.width > size.height) {
          expect(
            tester.getTopLeft(find.byType(FloatingActionButton)).dy,
            greaterThanOrEqualTo(
              tester.getBottomLeft(find.byType(DashboardScreen)).dy,
            ),
          );
        }
        await walk(tester);
        final last = find.widgetWithText(ExpenseTile, 'Bus 2');
        await Scrollable.ensureVisible(tester.element(last), alignment: 0.5);
        await tester.pumpAndSettle();
        expect(
          tester.getTopLeft(last).dy,
          greaterThanOrEqualTo(
            tester.getTopLeft(find.byType(ListView).first).dy,
          ),
        );
        expect(
          tester.getBottomLeft(last).dy,
          lessThanOrEqualTo(
            tester.getTopLeft(find.byType(FloatingActionButton)).dy,
          ),
        );
        final action = find.text('Voir tout');
        await tester.scrollUntilVisible(
          action,
          -100,
          scrollable: find
              .descendant(
                of: find.byType(DashboardScreen),
                matching: find.byType(Scrollable),
              )
              .first,
        );
        await tester.pumpAndSettle();
        await tester.tap(action);
        await tester.pumpAndSettle();
        expect(find.byType(ExpensesScreen), findsOneWidget);
        expect(
          tester
              .widget<ModernBottomNav>(find.byType(ModernBottomNav))
              .selectedIndex,
          1,
        );
        await walk(tester);
        for (final (icon, screen) in [
          (Icons.bar_chart_outlined, StatsScreen),
          (Icons.savings_outlined, BudgetScreen),
          (Icons.home_outlined, DashboardScreen),
        ]) {
          await tester.tap(find.byIcon(icon));
          await tester.pumpAndSettle();
          expect(find.byType(screen), findsOneWidget);
          if (screen == StatsScreen || screen == BudgetScreen) {
            await walk(tester);
          }
          expect(tester.takeException(), isNull);
        }
        await tester.tap(find.byType(FloatingActionButton));
        await tester.pumpAndSettle();
        expect(find.text('Route ajout'), findsOneWidget);
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        expect(find.byType(DashboardScreen), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    });
  }

  testWidgets('Formulaire en paysage à 150 % avec le clavier ouvert', (
    tester,
  ) async {
    await openApp(
      tester,
      const ExpensesFormScreen(),
      const Size(800, 360),
      1.5,
      [],
    );
    tester.view.viewInsets = const FakeViewPadding(bottom: 144);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Enregistrer la dépense'));
    await tester.pumpAndSettle();
    expect(find.text('Enregistrer la dépense').hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  for (final budget in <double?>[null, 1500]) {
    testWidgets('Sans dépenses, limite $budget', (tester) async {
      await openApp(
        tester,
        const DashboardScreen(),
        const Size(430, 932),
        1,
        [],
        limit: budget,
      );
      expect(find.text('0,00 MAD'), findsWidgets);
      if (budget == null) expect(find.text('Non défini'), findsNothing);
      await walk(tester);
      expect(find.byType(EmptyState), findsOneWidget);
      expect(find.textContaining('À ce rythme'), findsNothing);
      expect(find.text('Voir tout'), findsNothing);
    });
  }

  testWidgets('Sans limite, un ajout actualise le total et la projection', (
    tester,
  ) async {
    final provider = await openApp(
      tester,
      const DashboardScreen(),
      const Size(430, 932),
      1,
      [],
    );
    provider.add(entry(1, amount: 2500));
    await tester.pumpAndSettle();
    expect(find.text('2500,00 MAD'), findsWidgets);
    expect(find.textContaining('À ce rythme'), findsOneWidget);
    expect(find.text('Aucun budget défini pour ce mois.'), findsOneWidget);
    expect(find.byIcon(Icons.warning_amber_rounded), findsNothing);
    expect(
      find.descendant(
        of: find.byType(BudgetProgressCard),
        matching: find.byType(LinearProgressIndicator),
      ),
      findsNothing,
    );
    expect(
      tester
          .getSize(find.byType(BudgetAlertBanner, skipOffstage: false))
          .height,
      0,
    );
  });

  testWidgets('Budget dépassé, solde négatif et progression plafonnée', (
    tester,
  ) async {
    await openApp(tester, const DashboardScreen(), const Size(430, 932), 1, [
      entry(1, amount: 1200),
    ], limit: 1000);
    expect(find.text('-200,00 MAD'), findsOneWidget);
    expect(find.text('120 %'), findsOneWidget);
    expect(find.text('Budget dépassé !'), findsOneWidget);
    final progress = find.descendant(
      of: find.byType(BudgetProgressCard),
      matching: find.byType(LinearProgressIndicator),
    );
    expect(tester.widget<LinearProgressIndicator>(progress).value, 1);
  });
}
