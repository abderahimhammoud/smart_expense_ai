import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:smart_expense_ai/coach/coach_screen.dart';
import 'package:smart_expense_ai/coach/provider.dart';
import 'package:smart_expense_ai/coach/settings.dart';
import 'package:smart_expense_ai/providers/budget_provider.dart';
import 'package:smart_expense_ai/providers/expense_provider.dart';
import 'package:smart_expense_ai/services/storage_service.dart';
import 'package:smart_expense_ai/wallet_capture/ai_labs_provider.dart';

import 'fixture.dart';

void main() {
  testWidgets('standard Android builds expose all three local features', (
    tester,
  ) async {
    final flags = AiLabsProvider();
    expect(
      flags.coach,
      const bool.fromEnvironment('COACH', defaultValue: true),
    );
    expect(
      flags.photoExpense,
      const bool.fromEnvironment('PHOTO_EXPENSE', defaultValue: true),
    );
    expect(
      flags.walletCapture,
      const bool.fromEnvironment('WALLET_CAPTURE', defaultValue: true),
    );
    expect(
      flags.photoExpenseOnline,
      flags.photoExpense && const bool.fromEnvironment('PHOTO_EXPENSE_ONLINE'),
    );
    expect(
      flags.coachOnline,
      flags.coach &&
          const bool.fromEnvironment('COACH_ONLINE', defaultValue: true),
    );
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));
  const card = MaterialApp(
    home: Scaffold(body: CoachCard(month: '2026-04')),
  );
  testWidgets('flag off needs no provider', (tester) async {
    await tester.pumpWidget(card);
    expect(find.text('Ouvrir le coach'), findsNothing);
  });
  for (final row in <(String, double, double, Color?)>[
    ('green', 1200, 0, Colors.green),
    ('orange', 1200, 45, Colors.orange),
    ('red', 1200, 60, Colors.red),
    ('overBudget', 1900, 0, Colors.red),
    ('noBudget', 0, 0, null),
  ]) {
    testWidgets(row.$1, (tester) async {
      final budgets = BudgetProvider();
      if (row.$4 != null) {
        budgets.setLimit('2026-04', 1800);
      }
      final expenses = ExpenseProvider(
        initial: [
          if (row.$2 > 0) item(row.$2, 1),
          if (row.$3 > 0) item(row.$3, 20),
        ],
      );
      await tester.pumpWidget(
        ChangeNotifierProvider(
          create: (_) => CoachProvider(
            expenses,
            budgets,
            CoachSettingsProvider(StorageService()),
            clock: () => now,
          ),
          child: card,
        ),
      );
      expect(find.text('Ouvrir le coach'), findsOneWidget);
      if (row.$4 == null) {
        expect(find.text('Définissez un budget mensuel.'), findsOneWidget);
      } else {
        expect(
          tester
              .widget<LinearProgressIndicator>(
                find.byType(LinearProgressIndicator),
              )
              .color,
          row.$4,
        );
      }
      if (row.$1 == 'overBudget') {
        expect(find.textContaining('100,00 MAD'), findsOneWidget);
      }
      if (row.$1 == 'green') {
        expect(find.textContaining('≈ 54 MAD'), findsOneWidget);
        await tester.tap(find.text('Ouvrir le coach'));
        await tester.pumpAndSettle();
        final amount = find.byWidgetPredicate(
          (widget) =>
              widget is TextField &&
              widget.decoration?.labelText == 'Montant de l’achat',
        );
        await tester.scrollUntilVisible(
          amount,
          220,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.enterText(amount, '150');
        await tester.pump();
        expect(find.textContaining('Déconseillé'), findsOneWidget);
        await tester.scrollUntilVisible(
          find.text('Où va mon argent ?'),
          160,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Où va mon argent ?'));
        await tester.pump();
        expect(
          tester
              .element(find.byType(CoachScreen))
              .read<CoachProvider>()
              .messages
              .last
              .text,
          'Transport : 1200,00 MAD',
        );
      }
      await tester.pumpWidget(const SizedBox());
    });
  }
}
