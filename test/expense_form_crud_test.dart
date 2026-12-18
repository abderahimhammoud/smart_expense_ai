import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:smart_expense_ai/models/expense.dart';
import 'package:smart_expense_ai/providers/expense_provider.dart';
import 'package:smart_expense_ai/screens/expenses_form_screen.dart';
import 'package:smart_expense_ai/services/stats_service.dart';
import 'package:smart_expense_ai/utils/formatters.dart';

void main() {
  Future<ExpenseProvider> pumpHost(
    WidgetTester tester, {
    List<Expense> initial = const [],
  }) async {
    final provider = ExpenseProvider(initial: List<Expense>.from(initial));
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: provider,
        child: MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                Consumer<ExpenseProvider>(
                  builder: (context, p, _) =>
                      Text('Total : ${formatMad(StatsService.total(p.all))}'),
                ),
                Builder(
                  builder: (context) => TextButton(
                    onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const ExpensesFormScreen(),
                      ),
                    ),
                    child: const Text('Ouvrir ajout'),
                  ),
                ),
                Builder(
                  builder: (context) => TextButton(
                    onPressed: () {
                      final expense = provider.all.isEmpty
                          ? null
                          : provider.all.first;
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => ExpensesFormScreen(expense: expense),
                        ),
                      );
                    },
                    child: const Text('Ouvrir modification'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    return provider;
  }

  testWidgets(
    'Ajout : la dépense apparaît, les totaux changent, pas de doublon',
    (tester) async {
      final provider = await pumpHost(tester);

      await tester.tap(find.text('Ouvrir ajout'));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const ValueKey('expense-description')),
        'Courses',
      );
      await tester.enterText(
        find.byKey(const ValueKey('expense-amount')),
        '25,50',
      );

      // Deux clics rapides ne doivent créer qu'une seule dépense.
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Enregistrer la dépense'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Enregistrer la dépense'));
      await tester.tap(
        find.text('Enregistrer la dépense'),
        warnIfMissed: false,
      );
      await tester.pumpAndSettle();

      expect(provider.all.length, 1);
      expect(provider.all.first.description, 'Courses');
      expect(provider.all.first.amountMad, 25.5);
      expect(find.text('Total : 25,50 MAD'), findsOneWidget);
      expect(find.text('Dépense enregistrée'), findsOneWidget);
      expect(find.byType(ExpensesFormScreen), findsNothing);
    },
  );

  testWidgets(
    'Modification : la dépense est mise à jour et les totaux changent',
    (tester) async {
      final existing = Expense(
        id: '1',
        description: 'Taxi',
        amountMad: 40,
        date: DateTime(2026, 12, 10),
        category: 'Transport',
      );
      final provider = await pumpHost(tester, initial: [existing]);

      expect(find.text('Total : 40,00 MAD'), findsOneWidget);

      await tester.tap(find.text('Ouvrir modification'));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const ValueKey('expense-description')),
        'Taxi modifié',
      );
      await tester.enterText(
        find.byKey(const ValueKey('expense-amount')),
        '50',
      );
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Enregistrer les modifications'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Enregistrer les modifications'));
      await tester.pumpAndSettle();

      expect(provider.all.length, 1);
      expect(provider.all.first.id, '1');
      expect(provider.all.first.description, 'Taxi modifié');
      expect(provider.all.first.amountMad, 50);
      expect(find.text('Total : 50,00 MAD'), findsOneWidget);
      expect(find.text('Dépense enregistrée'), findsOneWidget);
    },
  );
}
