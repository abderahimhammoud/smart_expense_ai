import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:smart_expense_ai/photo_expense/photo_screen.dart';
import 'package:smart_expense_ai/photo_expense/photo_provider.dart';
import 'package:smart_expense_ai/photo_expense/ocr.dart';
import 'package:smart_expense_ai/providers/expense_provider.dart';
import 'package:smart_expense_ai/providers/rules_provider.dart';
import 'package:smart_expense_ai/routes.dart';
import 'package:smart_expense_ai/screens/expenses_form_screen.dart';

import 'fixtures/photo_expense_fixtures.dart';
import 'photo_provider_test.dart' show Memory, FakeFiles;

void main() {
  late ExpenseProvider expenses;
  Future<void> start(WidgetTester t, {bool auto = true}) async {
    expenses = ExpenseProvider();
    final files = FakeFiles();
    final p = PhotoExpenseProvider(
      enabled: true,
      expenses: expenses,
      rules: RulesProvider(),
      storage: Memory(),
      picker: files,
      ocr: FakeTextRecognizerService(clean),
      files: files,
      clock: () => today,
    );
    await p.initialize();
    await p.configure(auto: auto);
    await t.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: p),
          ChangeNotifierProvider.value(value: expenses),
        ],
        child: MaterialApp(
          home: const Scaffold(body: ScanButton()),
          onGenerateRoute: onGenerateRoute,
        ),
      ),
    );
    await t.tap(find.byTooltip('Scanner'));
    await t.pumpAndSettle();
    await t.tap(find.text('Prendre une photo'));
    await t.pumpAndSettle();
  }

  testWidgets('no feature provider leaves form unchanged', (t) async {
    await t.pumpWidget(const MaterialApp(home: ExpensesFormScreen()));
    await t.pumpAndSettle();
    expect(find.byTooltip('Scanner'), findsNothing);
  });
  testWidgets('review and save one edited draft', (t) async {
    await start(t, auto: false);
    expect(find.text('Texte lu'), findsOneWidget);
    await t.enterText(find.byType(TextFormField).first, 'Luna test');
    await t.enterText(find.byType(TextFormField).at(1), '41,50');
    await t.pumpAndSettle();
    final category = find.widgetWithText(ChoiceChip, 'Loisirs');
    await t.ensureVisible(category);
    await t.pumpAndSettle();
    await t.tap(category);
    await t.pumpAndSettle();
    final save = find.text('Enregistrer');
    await t.ensureVisible(save);
    await t.pumpAndSettle();
    await t.tap(save);
    await t.pumpAndSettle();
    expect(expenses.all.single.category, 'Loisirs');
    expect(expenses.all.single.amountMad, 41.5);
    expect(expenses.all.single.description, 'Luna test');
  });
  testWidgets('auto undo', (t) async {
    await start(t);
    expect(find.textContaining('39,50 MAD'), findsOneWidget);
    await t.tap(find.text('Annuler'));
    await t.pumpAndSettle();
    expect(expenses.all, isEmpty);
  });
  testWidgets('auto edit', (t) async {
    await start(t);
    await t.tap(find.text('Modifier'));
    await t.pumpAndSettle();
    expect(find.text('Modifier une dépense'), findsOneWidget);
    expect(expenses.all.length, 1);
  });
}
