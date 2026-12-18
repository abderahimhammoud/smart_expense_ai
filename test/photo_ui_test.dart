import 'dart:convert';
import 'dart:typed_data';

import 'package:smart_expense_ai/photo_expense/android_scan.dart';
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

class PreviewFiles extends FakeFiles implements ReceiptReader {
  @override
  Future<Uint8List> read(String path) async => base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=',
  );
}

void main() {
  late ExpenseProvider expenses;
  Future<void> start(
    WidgetTester t, {
    bool auto = true,
    bool fromForm = false,
  }) async {
    expenses = ExpenseProvider();
    final files = PreviewFiles();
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
          home: fromForm
              ? const ExpensesFormScreen()
              : const Scaffold(body: ScanButton()),
          onGenerateRoute: onGenerateRoute,
        ),
      ),
    );
    if (fromForm) return;
    await t.tap(find.byTooltip('Scanner'));
    await t.pumpAndSettle();
    await t.tap(find.text('Prendre une photo'));
    await t.pumpAndSettle();
    expect(expenses.all, isEmpty);
    await t.tap(find.text('Analyser le ticket'));
    await t.pumpAndSettle();
    expect(expenses.all, isEmpty);
    final action = find.text(
      auto ? 'Confirmer l’ajout' : 'Vérifier la dépense',
    );
    await t.ensureVisible(action);
    await t.tap(action);
    await t.pumpAndSettle();
    if (auto) expect(expenses.all, hasLength(1));
  }

  testWidgets('no feature provider leaves form unchanged', (t) async {
    await t.pumpWidget(const MaterialApp(home: ExpensesFormScreen()));
    await t.pumpAndSettle();
    expect(find.byTooltip('Scanner'), findsNothing);
  });
  testWidgets('Annuler le scanner conserve la saisie du formulaire', (t) async {
    await start(t, fromForm: true);
    await t.enterText(find.byKey(const ValueKey('expense-amount')), '32,50');
    await t.enterText(
      find.byKey(const ValueKey('expense-description')),
      'Trajet',
    );
    await t.pump(const Duration(milliseconds: 350));
    await t.pumpAndSettle();
    final scan = find.text('Scanner un ticket');
    await t.ensureVisible(scan);
    await t.pumpAndSettle();
    await t.tap(scan);
    await t.pumpAndSettle();
    expect(find.text('Prendre une photo'), findsOneWidget);
    await t.pageBack();
    await t.pumpAndSettle();
    expect(find.text('32,50'), findsOneWidget);
    expect(find.text('Trajet'), findsOneWidget);
    expect(expenses.all, isEmpty);
  });
  testWidgets('review and save one edited draft', (t) async {
    await start(t, auto: false);
    expect(find.text('Texte lu'), findsOneWidget);
    await t.enterText(
      find.byKey(const ValueKey('expense-description')),
      'Luna test',
    );
    await t.enterText(find.byKey(const ValueKey('expense-amount')), '41,50');
    await t.pumpAndSettle();
    final category = find.text('Loisirs').last;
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
    expect(find.text('Modifier la dépense'), findsOneWidget);
    expect(expenses.all.length, 1);
  });
}
