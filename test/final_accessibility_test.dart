import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:smart_expense_ai/models/expense.dart';
import 'package:smart_expense_ai/providers/auth_provider.dart';
import 'package:smart_expense_ai/providers/budget_provider.dart';
import 'package:smart_expense_ai/providers/expense_provider.dart';
import 'package:smart_expense_ai/screens/expenses_screen.dart';
import 'package:smart_expense_ai/screens/home_shell.dart';
import 'package:smart_expense_ai/screens/register_screen.dart';
import 'package:smart_expense_ai/theme/app_theme.dart';
import 'package:smart_expense_ai/theme/category_style.dart';
import 'package:smart_expense_ai/widgets/expense_amount_input.dart';
import 'package:smart_expense_ai/widgets/expense_donut_chart.dart';
import 'package:smart_expense_ai/widgets/expense_tile.dart';
import 'package:smart_expense_ai/widgets/financial_overview_card.dart';
import 'package:smart_expense_ai/widgets/statistics_summary_card.dart';

class _Registration extends AuthProvider {
  bool accepted = false;

  @override
  Future<bool> register({
    required String username,
    required String name,
    required String email,
    required String password,
  }) async => accepted;
}

double contrast(Color a, Color b) {
  final x = a.computeLuminance(), y = b.computeLuminance();
  return (math.max(x, y) + .05) / (math.min(x, y) + .05);
}

void main() {
  testWidgets('Seule une inscription réussie révèle la route de session', (
    t,
  ) async {
    final auth = _Registration();
    await t.pumpWidget(
      ChangeNotifierProvider<AuthProvider>.value(
        value: auth,
        child: MaterialApp(
          theme: AppTheme.light,
          home: const Scaffold(body: Text('Session')),
        ),
      ),
    );
    Navigator.of(t.element(find.text('Session')))
        .push(MaterialPageRoute<void>(builder: (_) => const RegisterScreen()));
    await t.pumpAndSettle();
    final values = [
      'demo',
      'Demo',
      'demo@example.invalid',
      'Fictif1200',
      'Fictif1200',
    ];
    for (final (i, value) in values.indexed) {
      await t.enterText(find.byType(TextFormField).at(i), value);
    }
    Future<void> submit() async {
      final button = find.text('Créer mon compte');
      await t.ensureVisible(button);
      await t.pumpAndSettle();
      await t.tap(button);
      await t.pumpAndSettle();
    }

    await submit();
    expect(find.byType(RegisterScreen), findsOneWidget);
    expect(find.byType(SnackBar), findsOneWidget);
    await t.pump(const Duration(seconds: 5));
    await t.pumpAndSettle();
    auth.accepted = true;
    await submit();
    expect(find.byType(RegisterScreen), findsNothing);
    expect(find.text('Session'), findsOneWidget);
  });
  final taxi = Expense(
    id: 'taxi',
    description: 'Taxi',
    category: 'Transport',
    date: DateTime.now(),
    amountMad: 12.75,
  );
  for (final theme in [AppTheme.light, AppTheme.dark]) {
    final colors = theme.colorScheme;
    test('Alertes et contours sur les surfaces ${theme.brightness}', () {
      for (final bg in [
        colors.surface,
        theme.scaffoldBackgroundColor,
        colors.surfaceContainerHigh,
      ]) {
        for (final fg in [
          colors.onSurfaceVariant,
          colors.error,
          colors.budgetSuccess,
          colors.budgetWarning,
        ]) {
          expect(
            contrast(fg, bg),
            greaterThanOrEqualTo(4.5),
            reason: '$fg / $bg',
          );
        }
        for (final border in [
          theme.inputDecorationTheme.enabledBorder!,
          theme.inputDecorationTheme.focusedBorder!,
        ]) {
          expect(
            contrast(border.borderSide.color, bg),
            greaterThanOrEqualTo(3),
          );
        }
      }
    });

    testWidgets(
      'Montant, focus clavier et légende interactive ${theme.brightness}',
      (t) async {
        final controller = TextEditingController();
        addTearDown(controller.dispose);
        await t.pumpWidget(
          MaterialApp(
            theme: theme,
            home: Scaffold(
              body: SingleChildScrollView(
                child: Column(
                  children: [
                    ExpenseAmountInput(controller: controller),
                    const ExpenseDonutChart(
                      categories: [MapEntry('Transport', 12.75)],
                      total: 12.75,
                      showProgress: true,
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
        await t.pumpAndSettle();
        final field = t.widget<TextField>(find.byType(TextField));
        final border = field.decoration!.enabledBorder!.borderSide;
        expect(
          contrast(border.color, field.decoration!.fillColor!),
          greaterThanOrEqualTo(3),
        );
        final progress = t.widget<LinearProgressIndicator>(
          find.byType(LinearProgressIndicator),
        );
        expect(
          contrast(progress.color!, progress.backgroundColor!),
          greaterThanOrEqualTo(3),
        );
        expect(
          contrast(
            categoryForegroundColor,
            categoryBackgroundColor('Transport'),
          ),
          greaterThanOrEqualTo(4.5),
        );
        await t.sendKeyEvent(LogicalKeyboardKey.tab);
        await t.pumpAndSettle();
        expect(
          t.widget<EditableText>(find.byType(EditableText)).focusNode.hasFocus,
          isTrue,
        );
        await t.sendKeyEvent(LogicalKeyboardKey.tab);
        await t.pumpAndSettle();
        await t.sendKeyEvent(LogicalKeyboardKey.enter);
        await t.pumpAndSettle();
        expect(
          find.bySemanticsLabel('Transport, 12,75 MAD, 100 %'),
          findsOneWidget,
        );
      },
    );
  }

  testWidgets(
    'Montant élevé à 200 % sans réduction de police ni perte de centimes',
    (t) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(320, 640);
      addTearDown(t.view.reset);
      await t.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: MediaQuery(
            data: const MediaQueryData(
              size: Size(320, 640),
              textScaler: TextScaler.linear(2),
            ),
            child: Scaffold(
              body: SingleChildScrollView(
                child: ExpenseTile(
                  expense: taxi.copyWith(
                    description: 'Trajet très long ' * 12,
                    amountMad: 1234567.89,
                  ),
                  pastel: true,
                  onDetails: () {},
                ),
              ),
            ),
          ),
        ),
      );
      final amount = find.text('1234567,89 MAD');
      expect(amount, findsOneWidget);
      expect(
        find.ancestor(of: amount, matching: find.byType(FittedBox)),
        findsNothing,
      );
      expect(
        t.getSize(find.byType(IconButton)).shortestSide,
        greaterThanOrEqualTo(48),
      );
      expect(t.takeException(), isNull);
    },
  );

  testWidgets(
    'Annuler reste accessible en paysage avec une longue description',
    (t) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(800, 360);
      addTearDown(t.view.reset);
      t.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
      final expenses = ExpenseProvider(
        initial: [taxi.copyWith(description: 'Trajet ' * 35)],
      );
      await t.pumpWidget(
        ChangeNotifierProvider.value(
          value: expenses,
          child: MaterialApp(
            theme: AppTheme.dark,
            home: const ExpensesScreen(),
          ),
        ),
      );
      await t.pumpAndSettle();
      expect(find.byTooltip('Ajouter une dépense'), findsOneWidget);
      final row = find.byTooltip(
        'Détails de ${expenses.all.single.description}',
      );
      for (var i = 0; i < 20 && row.hitTestable().evaluate().isEmpty; i++) {
        await t.dragFrom(const Offset(300, 240), const Offset(0, -100));
        await t.pumpAndSettle();
      }
      await t.tap(row.hitTestable());
      await t.pumpAndSettle();
      await t.ensureVisible(find.text('Supprimer'));
      await t.pumpAndSettle();
      await t.tap(find.text('Supprimer'));
      await t.pumpAndSettle();
      expect(find.text('Oui').hitTestable(), findsOneWidget);
      await t.tap(find.text('Non').hitTestable());
      await t.pumpAndSettle();
      expect(expenses.all.single.id, taxi.id);
      expect(find.byType(AlertDialog), findsNothing);
    },
  );

  testWidgets(
    'Dashboard et statistiques suivent ajout, modification et suppression',
    (t) async {
      final expenses = ExpenseProvider();
      await t.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: expenses),
            ChangeNotifierProvider(create: (_) => BudgetProvider()),
          ],
          child: MaterialApp(theme: AppTheme.light, home: const HomeShell()),
        ),
      );
      await t.pumpAndSettle();
      Future<void> verify(double total) async {
        await t.pumpAndSettle();
        expect(
          t
              .widget<FinancialOverviewCard>(find.byType(FinancialOverviewCard))
              .info
              .spent,
          total,
        );
        await t.tap(find.byTooltip('Statistiques'));
        await t.pumpAndSettle();
        expect(
          t
              .widget<StatisticsSummaryCard>(find.byType(StatisticsSummaryCard))
              .stats
              .total,
          total,
        );
        await t.tap(find.byTooltip('Accueil'));
        await t.pumpAndSettle();
      }

      await verify(0);
      expenses.add(taxi);
      await verify(12.75);
      expenses.update(taxi.copyWith(amountMad: 98.25, category: 'Loisirs'));
      await verify(98.25);
      expenses.delete(taxi.id);
      await verify(0);
    },
  );
}
