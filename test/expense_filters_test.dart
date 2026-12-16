import 'package:flutter_test/flutter_test.dart';
import 'package:smart_expense_ai/models/expense.dart';
import 'package:smart_expense_ai/utils/expense_filters.dart';

void main() {
  final expenses = [
    Expense(
      id: '1',
      description: 'Train',
      category: 'Transport',
      date: DateTime(2026, 11, 5),
      amountMad: 150,
    ),
    Expense(
      id: '2',
      description: 'Café',
      category: 'Alimentation',
      date: DateTime(2026, 12, 10),
      amountMad: 25,
    ),
    Expense(
      id: '3',
      description: 'Loyer',
      category: 'Logement',
      date: DateTime(2026, 12, 1),
      amountMad: 1800,
    ),
  ];

  List<String> ids(SortOrder sort) =>
      applyFilters(expenses, sort: sort).map((e) => e.id).toList();

  group('applyFilters — tri (T15)', () {
    test('date décroissante', () {
      expect(ids(SortOrder.dateDesc), ['2', '3', '1']);
    });

    test('date croissante', () {
      expect(ids(SortOrder.dateAsc), ['1', '3', '2']);
    });

    test("l'ordre par date s'inverse", () {
      expect(
        ids(SortOrder.dateAsc),
        ids(SortOrder.dateDesc).reversed.toList(),
      );
    });

    test('montant décroissant', () {
      expect(ids(SortOrder.amountDesc), ['3', '1', '2']);
    });

    test('montant croissant', () {
      expect(ids(SortOrder.amountAsc), ['2', '1', '3']);
    });

    test('ne modifie pas la liste source', () {
      final copy = List<Expense>.from(expenses);
      applyFilters(expenses, sort: SortOrder.dateAsc);
      expect(expenses, copy);
    });
  });
}
