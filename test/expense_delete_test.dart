import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:smart_expense_ai/models/expense.dart';
import 'package:smart_expense_ai/providers/expense_provider.dart';
import 'package:smart_expense_ai/screens/expenses_screen.dart';
import 'package:smart_expense_ai/services/stats_service.dart';
import 'package:smart_expense_ai/utils/formatters.dart';

void main() {
  final expenses = [
    Expense(
      id: '1',
      description: 'Taxi',
      amountMad: 40,
      date: DateTime(2026, 12, 10),
      category: 'Transport',
    ),
    Expense(
      id: '2',
      description: 'Café',
      amountMad: 25,
      date: DateTime(2026, 12, 9),
      category: 'Alimentation',
    ),
  ];

  Future<ExpenseProvider> pumpScreen(WidgetTester tester) async {
    final provider = ExpenseProvider(initial: List<Expense>.from(expenses));
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: provider,
        child: MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                Consumer<ExpenseProvider>(
                  builder: (context, p, _) => Text(
                    'Total test : ${formatMad(StatsService.total(p.all))}',
                  ),
                ),
                const Expanded(child: ExpensesScreen()),
              ],
            ),
          ),
        ),
      ),
    );
    return provider;
  }

  testWidgets('T10 : supprimer met à jour les totaux, ANNULER restaure', (
    tester,
  ) async {
    final provider = await pumpScreen(tester);

    expect(find.text('Total test : 65,00 MAD'), findsOneWidget);
    expect(find.byType(Dismissible), findsNWidgets(2));

    await tester.drag(find.text('Taxi'), const Offset(-500, 0));
    await tester.pumpAndSettle();

    expect(find.text('Supprimer cette dépense ?'), findsOneWidget);
    await tester.tap(find.text('Oui'));
    await tester.pumpAndSettle();

    expect(provider.all.map((e) => e.id).toList(), ['2']);
    expect(find.text('Total test : 25,00 MAD'), findsOneWidget);
    expect(find.text('Taxi'), findsNothing);

    expect(find.text('ANNULER'), findsOneWidget);
    await tester.tap(find.text('ANNULER'));
    await tester.pumpAndSettle();

    expect(provider.all.map((e) => e.id).toList()..sort(), ['1', '2']);
    expect(find.text('Total test : 65,00 MAD'), findsOneWidget);
    expect(find.text('Taxi'), findsOneWidget);
  });

  testWidgets('Répondre Non garde la dépense', (tester) async {
    final provider = await pumpScreen(tester);

    await tester.drag(find.text('Taxi'), const Offset(-500, 0));
    await tester.pumpAndSettle();

    expect(find.text('Supprimer cette dépense ?'), findsOneWidget);
    await tester.tap(find.text('Non'));
    await tester.pumpAndSettle();

    expect(provider.all.length, 2);
    expect(find.text('Total test : 65,00 MAD'), findsOneWidget);
    expect(find.text('Taxi'), findsOneWidget);
    expect(find.text('ANNULER'), findsNothing);
  });
}
