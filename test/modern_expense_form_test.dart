import 'package:smart_expense_ai/providers/rules_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:smart_expense_ai/models/expense.dart';
import 'package:smart_expense_ai/providers/expense_provider.dart';
import 'package:smart_expense_ai/screens/expenses_form_screen.dart';
import 'package:smart_expense_ai/theme/app_theme.dart';
import 'package:smart_expense_ai/widgets/category_picker_grid.dart';
import 'package:smart_expense_ai/utils/formatters.dart';
import 'package:smart_expense_ai/utils/validators.dart';

void main() {
  final amount = find.byKey(const ValueKey('expense-amount'));
  final description = find.byKey(const ValueKey('expense-description'));
  final save = find.text('Enregistrer la dépense');
  Future<ExpenseProvider> open(
    WidgetTester t, {
    Expense? expense,
    List<Expense>? initial,
    bool dark = false,
  }) async {
    final provider = ExpenseProvider(initial: initial);
    await t.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: provider),
          ChangeNotifierProvider(create: (_) => RulesProvider()),
        ],
        child: MaterialApp(
          theme: dark ? AppTheme.dark : AppTheme.light,
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => ExpensesFormScreen(expense: expense),
                  ),
                ),
                child: const Text('Ouvrir'),
              ),
            ),
          ),
        ),
      ),
    );
    await t.tap(find.text('Ouvrir'));
    await t.pumpAndSettle();
    return provider;
  }

  Future<void> tap(WidgetTester t, Finder f) async {
    await t.pump(const Duration(milliseconds: 350));
    await t.pumpAndSettle();
    await t.ensureVisible(f);
    await t.pumpAndSettle();
    await t.tap(f);
    await t.pumpAndSettle();
  }

  testWidgets(
    'Most used category leads, ties use recency, manual choices stay put',
    (t) async {
      final now = DateTime.now();
      Expense item(int day, String name) => Expense(
        id: '$day',
        description: name,
        amountMad: 10,
        date: now.subtract(Duration(days: day)),
        category: name,
      );
      final items = [
        item(0, 'Transport'),
        item(1, 'Santé'),
        item(2, 'Loisirs'),
        item(3, 'Santé'),
        item(4, 'Loisirs'),
      ];
      final provider = await open(t, initial: items);
      CategoryPickerGrid grid() =>
          t.widget<CategoryPickerGrid>(find.byType(CategoryPickerGrid));
      expect(grid().categories.take(3), ['Santé', 'Loisirs', 'Transport']);
      expect(grid().selected, 'Santé');
      await t.enterText(description, 'Taxi');
      await t.pump(const Duration(milliseconds: 350));
      expect(grid().selected, 'Transport');
      await t.enterText(description, '');
      await t.pumpAndSettle();
      expect(grid().selected, 'Santé');
      await tap(t, find.text('Études'));
      await t.enterText(amount, '13');
      await tap(t, save);
      expect(
        provider.all.singleWhere((e) => e.amountMad == 13).category,
        'Études',
      );
    },
  );

  testWidgets('Phone grid uses two equal rows and Save follows the fields', (
    t,
  ) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(390, 844);
    addTearDown(t.view.reset);
    await open(t);
    final grid = t.widget<CategoryPickerGrid>(find.byType(CategoryPickerGrid));
    final rows = <double, int>{};
    for (final name in grid.categories) {
      final top = t
          .getTopLeft(
            find
                .ancestor(of: find.text(name), matching: find.byType(InkWell))
                .first,
          )
          .dy;
      rows[top] = (rows[top] ?? 0) + 1;
    }
    expect(rows.values, [4, 4]);
    final date = find.byType(InputDecorator).last;
    final button = find.widgetWithText(
      ElevatedButton,
      'Enregistrer la dépense',
    );
    expect(
      t.getTopLeft(button).dy - t.getBottomLeft(date).dy,
      inInclusiveRange(0, 52),
    );
  });

  for (final input in ['', '-1', 'abc', '0', '100001']) {
    testWidgets('Refus du montant « $input » et note trop longue', (t) async {
      final provider = await open(t);
      await t.enterText(amount, input);
      await t.enterText(description, 'x' * 101);
      await tap(t, save);
      expect(
        find.text(Validators.validateAmount(input)!.replaceAll(' DH', ' MAD')),
        findsOneWidget,
      );
      expect(
        find.text(Validators.validateDescription('x' * 101)!),
        findsOneWidget,
      );
      expect(provider.all, isEmpty);
    });
  }
  testWidgets('Save an amount and category without typing a note', (t) async {
    final provider = await open(t);
    t.view.viewInsets = const FakeViewPadding(bottom: 230);
    addTearDown(t.view.reset);
    await t.enterText(amount, '25,50');
    await t.pumpAndSettle();
    expect(save.hitTestable(), findsOneWidget);
    await tap(t, find.text('Alimentation'));
    await t.tap(save);
    await t.pumpAndSettle();
    expect(provider.all.single.amountMad, 25.50);
    expect(provider.all.single.category, 'Alimentation');
    expect(provider.all.single.description, 'Alimentation');
  });
  testWidgets('Tabulation, choix manuel après effacement et annulation', (
    t,
  ) async {
    final provider = await open(t);
    await t.enterText(amount, '10.75');
    await t.sendKeyEvent(LogicalKeyboardKey.tab);
    await t.pumpAndSettle();
    expect(
      t
          .widget<EditableText>(
            find.descendant(
              of: description,
              matching: find.byType(EditableText),
            ),
          )
          .focusNode
          .hasFocus,
      isTrue,
    );
    await tap(t, find.text('Loisirs'));
    await t.enterText(description, 'Taxi');
    await t.enterText(description, '');
    await t.enterText(description, 'Bus vers ENIAD');
    await t.pump(const Duration(milliseconds: 350));
    await t.pumpAndSettle();
    expect(
      t.widget<CategoryPickerGrid>(find.byType(CategoryPickerGrid)).selected,
      'Loisirs',
    );
    expect(find.text('Suggestion : Transport'), findsOneWidget);
    await t.pageBack();
    await t.pumpAndSettle();
    await tap(t, find.text('Continuer la saisie'));
    expect(find.text('Bus vers ENIAD'), findsOneWidget);
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    await tap(t, find.text('Abandonner'));
    expect(find.byType(ExpensesFormScreen), findsNothing);
    expect(provider.all, isEmpty);
  });
  testWidgets('Date choisie et précision décimale', (t) async {
    final provider = await open(t);
    await t.enterText(amount, '123.45');
    await t.enterText(description, 'Bus');
    await tap(t, find.byIcon(Icons.calendar_today));
    final now = DateTime.now();
    if (now.day == 1) {
      await t.tap(find.byIcon(Icons.chevron_left));
      await t.pumpAndSettle();
    }
    await t.tap(find.text('1').last);
    await t.pumpAndSettle();
    await t.tap(find.text('Valider'));
    await t.pumpAndSettle();
    await tap(t, save);
    expect(
      provider.all.single.date,
      DateTime(now.year, now.day == 1 ? now.month - 1 : now.month, 1),
    );
    expect(provider.all.single.amountMad, 123.45);
  });
  testWidgets(
    'Modification introuvable : conserver les champs sans confirmation',
    (t) async {
      final e = Expense(
        id: 'gone',
        description: 'Bus',
        amountMad: 23.5,
        date: DateTime(2024, 1, 5),
        category: 'Transport',
      );
      final provider = await open(t, expense: e);
      expect(find.text(formatDate(e.date)), findsOneWidget);
      expect(find.text('23.5'), findsOneWidget);
      await t.enterText(description, 'Bus modifié');
      await tap(t, find.text('Enregistrer les modifications'));
      expect(find.text('Bus modifié'), findsOneWidget);
      expect(find.text('Dépense enregistrée'), findsNothing);
      expect(provider.all, isEmpty);
    },
  );
  for (final dark in [true, false]) {
    testWidgets('320 × 640, clavier et texte à 200 %, sombre=$dark', (t) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(320, 640);
      t.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(t.view.reset);
      addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
      final provider = await open(t, dark: dark);
      t.view.viewInsets = const FakeViewPadding(bottom: 270);
      await t.enterText(amount, '100000,00');
      await t.enterText(description, 'Bus');
      await tap(t, save);
      expect(provider.all.single.amountMad, 100000);
      expect(t.takeException(), isNull);
    });
  }
}
