import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:smart_expense_ai/models/expense.dart';
import 'package:smart_expense_ai/providers/expense_provider.dart';
import 'package:smart_expense_ai/screens/expenses_form_screen.dart';
import 'package:smart_expense_ai/screens/expenses_screen.dart';

void main() {
  testWidgets('Ajout puis ouverture d’une dépense existante', (tester) async {
    final expense = Expense(
      id: '1',
      description: 'Bus',
      amountMad: 12,
      date: DateTime.now(),
      category: 'Transport',
    );
    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => ExpenseProvider(initial: [expense]),
        child: const MaterialApp(home: ExpensesScreen()),
      ),
    );

    final form = find.byType(ExpensesFormScreen);
    await tester.tap(find.byType(FloatingActionButton));
    await tester.pumpAndSettle();
    expect(tester.widget<ExpensesFormScreen>(form).expense, isNull);

    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Bus'));
    await tester.pumpAndSettle();
    expect(find.text('Détails de la dépense'), findsOneWidget);
    await tester.ensureVisible(find.text('Modifier'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Modifier'));
    await tester.pumpAndSettle();
    expect(tester.widget<ExpensesFormScreen>(form).expense, expense);
    expect(find.text('Bus'), findsOneWidget);
  });
}
