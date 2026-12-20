import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:smart_expense_ai/models/expense.dart';
import 'package:smart_expense_ai/providers/expense_provider.dart';
import 'package:smart_expense_ai/repositories/expense_repository.dart';
import 'package:smart_expense_ai/screens/expenses_form_screen.dart';
import 'package:smart_expense_ai/utils/expense_filters.dart';

class _Store extends ExpenseRepository {
  final pending = Completer<void>();
  int attempts = 0;

  @override
  Future<void> add(String userId, Expense expense) async {
    if (++attempts == 1) await pending.future;
  }

  @override
  Future<void> delete(String userId, String expenseId) async {
    throw StateError('Disk unavailable');
  }
}

void main() {
  final entry = Expense(
    id: 'a',
    description: 'Café',
    category: 'Autres',
    amountMad: 12,
    date: DateTime(2026, 1, 1),
  );

  test('Search accepts unaccented French and Arabic without vowel marks', () {
    expect(applyFilters([entry], query: 'CAFE'), [entry]);
    final arabic = Expense(
      id: 'b',
      description: 'أَكْل',
      category: 'Autres',
      amountMad: 10,
      date: entry.date,
    );
    expect(applyFilters([arabic], query: 'اكل'), [arabic]);
  });

  test(
    'Failed deletion keeps the expense and stale undo cannot duplicate it',
    () async {
      final provider = ExpenseProvider(
        userId: 'one',
        repository: _Store(),
        initial: [entry],
      );
      final snapshot = provider.all;
      await expectLater(provider.commit(before: entry), throwsStateError);
      await expectLater(provider.commit(after: entry), throwsStateError);
      expect(provider.all, same(snapshot));
      expect(provider.all, [entry]);
    },
  );

  test('An in-flight save cannot populate a different session', () async {
    final store = _Store();
    final provider = ExpenseProvider(userId: 'one', repository: store);
    final write = provider.commit(after: entry);
    await Future<void>.delayed(Duration.zero);
    expect(store.attempts, 1);
    provider.clearUser();
    store.pending.complete();
    await expectLater(write, throwsStateError);
    expect(provider.all, isEmpty);
  });

  testWidgets('A slow, failed save preserves the amount and allows one retry', (
    t,
  ) async {
    final store = _Store();
    final provider = ExpenseProvider(userId: 'one', repository: store);
    await t.pumpWidget(
      ChangeNotifierProvider.value(
        value: provider,
        child: MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => const ExpensesFormScreen(),
                  ),
                ),
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      ),
    );
    await t.tap(find.text('Open'));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const ValueKey('expense-amount')), '١٢٫٥٠');
    await t.pumpAndSettle();
    final save = find.text('Enregistrer la dépense');
    await t.ensureVisible(save);
    await t.tap(save);
    await t.pump();
    expect(find.text('Enregistrement en cours…'), findsOneWidget);
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(find.byType(ExpensesFormScreen), findsOneWidget);
    expect(provider.all, isEmpty);
    expect(store.attempts, 1);
    store.pending.completeError(StateError('Disk unavailable'));
    await t.pumpAndSettle();
    expect(find.textContaining('Enregistrement impossible'), findsOneWidget);
    expect(find.text('12.50'), findsOneWidget);
    expect(provider.all, isEmpty);
    await t.pump(const Duration(seconds: 5));
    await t.pumpAndSettle();
    await t.tap(save);
    await t.pumpAndSettle();
    expect(store.attempts, 2);
    expect(provider.all.single.amountMad, 12.5);
    expect(find.text('Dépense enregistrée'), findsOneWidget);
  });
}
