import 'package:smart_expense_ai/widgets/category_picker_grid.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:smart_expense_ai/models/expense.dart';
import 'package:smart_expense_ai/providers/expense_provider.dart';
import 'package:smart_expense_ai/providers/rules_provider.dart';
import 'package:smart_expense_ai/screens/expenses_form_screen.dart';

void main() {
  String selectedCategory(WidgetTester tester) {
    return tester
        .widget<CategoryPickerGrid>(find.byType(CategoryPickerGrid))
        .selected;
  }

  Future<(ExpenseProvider, RulesProvider)> pumpForm(
    WidgetTester tester, {
    Expense? expense,
  }) async {
    final expenses = ExpenseProvider();
    final rules = RulesProvider();
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: expenses),
          ChangeNotifierProvider.value(value: rules),
        ],
        child: MaterialApp(home: ExpensesFormScreen(expense: expense)),
      ),
    );
    return (expenses, rules);
  }

  Future<void> typeDescription(WidgetTester tester, String text) async {
    await tester.enterText(
      find.byKey(const ValueKey('expense-description')),
      text,
    );
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pumpAndSettle();
  }

  Future<void> pickCategory(WidgetTester tester, String category) async {
    await tester.ensureVisible(find.text(category).last);
    await tester.pumpAndSettle();
    await tester.tap(find.text(category).last);
    await tester.pumpAndSettle();
  }

  testWidgets('T08 : « Bus vers ENIAD » suggère et applique Transport', (
    tester,
  ) async {
    await pumpForm(tester);

    await typeDescription(tester, 'Bus vers ENIAD');

    expect(find.text('Suggestion : Transport'), findsOneWidget);
    expect(selectedCategory(tester), 'Transport');
  });

  testWidgets('T18 : une description inconnue suggère Autres', (tester) async {
    await pumpForm(tester);

    await typeDescription(tester, 'xyz');

    expect(find.text('Suggestion : Autres'), findsOneWidget);
    expect(selectedCategory(tester), 'Autres');
  });

  testWidgets('T06 : la catégorie manuelle prime toujours sur la suggestion', (
    tester,
  ) async {
    await pumpForm(tester);

    await typeDescription(tester, 'xyz');
    await pickCategory(tester, 'Alimentation');
    expect(selectedCategory(tester), 'Alimentation');

    await typeDescription(tester, 'Bus vers ENIAD');

    expect(find.text('Suggestion : Transport'), findsOneWidget);
    expect(selectedCategory(tester), 'Alimentation');
    expect(find.text('Mémoriser cette règle'), findsOneWidget);
  });

  testWidgets('Appliquer la suggestion remplace la catégorie', (tester) async {
    await pumpForm(tester);

    await typeDescription(tester, 'xyz');
    await pickCategory(tester, 'Alimentation');
    await typeDescription(tester, 'Bus vers ENIAD');
    expect(selectedCategory(tester), 'Alimentation');

    await tester.ensureVisible(find.text('Appliquer'));
    await tester.tap(find.text('Appliquer'));
    await tester.pumpAndSettle();
    expect(find.text('Appliquer'), findsNothing);

    expect(selectedCategory(tester), 'Transport');
    expect(find.text('Mémoriser cette règle'), findsNothing);
  });

  testWidgets('La règle mémorisée s\u2019applique à la saisie suivante', (
    tester,
  ) async {
    final (expenses, rules) = await pumpForm(tester);

    await typeDescription(tester, 'Bus vers ENIAD');
    await pickCategory(tester, 'Alimentation');

    await tester.ensureVisible(find.text('Mémoriser cette règle'));
    await tester.tap(find.text('Mémoriser cette règle'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('expense-amount')), '20');

    await tester.ensureVisible(find.text('Enregistrer la dépense'));
    await tester.tap(find.text('Enregistrer la dépense'));
    await tester.pumpAndSettle();

    expect(expenses.all.length, 1);
    expect(expenses.all.first.category, 'Alimentation');
    expect(rules.rules.first.isUser, isTrue);
    expect(rules.rules.first.keyword, 'bus');
    expect(rules.rules.first.category, 'Alimentation');

    // Même description dans un nouveau formulaire : la règle mémorisée gagne.
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: ExpenseProvider()),
          ChangeNotifierProvider.value(value: rules),
        ],
        child: const MaterialApp(home: ExpensesFormScreen()),
      ),
    );
    await typeDescription(tester, 'Bus vers ENIAD');
    expect(find.text('Suggestion : Alimentation'), findsOneWidget);
    expect(selectedCategory(tester), 'Alimentation');
  });

  testWidgets('En modification, la catégorie reste manuelle dès le départ', (
    tester,
  ) async {
    await pumpForm(
      tester,
      expense: Expense(
        id: '1',
        description: 'xyz',
        amountMad: 10,
        date: DateTime(2026, 12, 10),
        category: 'Loisirs',
      ),
    );

    expect(selectedCategory(tester), 'Loisirs');
    await typeDescription(tester, 'Bus vers ENIAD');

    expect(find.text('Suggestion : Transport'), findsOneWidget);
    expect(selectedCategory(tester), 'Loisirs');
  });
}
