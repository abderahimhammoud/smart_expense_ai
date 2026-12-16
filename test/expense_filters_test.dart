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
    Expense(
      id: '4',
      description: 'Taxi',
      category: 'Transport',
      date: DateTime(2026, 12, 8),
      amountMad: 40,
    ),
    Expense(
      id: '5',
      description: 'Grand taxi',
      category: 'Transport',
      date: DateTime(2026, 12, 9),
      amountMad: 60,
    ),
  ];

  List<String> ids(SortOrder sort) =>
      applyFilters(expenses, sort: sort).map((e) => e.id).toList();

  group('applyFilters — tri (T15)', () {
    test('date décroissante', () {
      expect(ids(SortOrder.dateDesc), ['2', '5', '4', '3', '1']);
    });

    test('date croissante', () {
      expect(ids(SortOrder.dateAsc), ['1', '3', '4', '5', '2']);
    });

    test("l'ordre par date s'inverse", () {
      expect(
        ids(SortOrder.dateAsc),
        ids(SortOrder.dateDesc).reversed.toList(),
      );
    });

    test('montant décroissant', () {
      expect(ids(SortOrder.amountDesc), ['3', '1', '5', '4', '2']);
    });

    test('montant croissant', () {
      expect(ids(SortOrder.amountAsc), ['2', '4', '5', '1', '3']);
    });

    test('ne modifie pas la liste source', () {
      final copy = List<Expense>.from(expenses);
      applyFilters(expenses, sort: SortOrder.dateAsc);
      expect(expenses, copy);
    });
  });

  group('applyFilters — recherche (M3-06)', () {
    List<String> searchIds(String query) =>
        applyFilters(expenses, query: query).map((e) => e.id).toList();

    test('« taxi » trouve « Taxi » et « Grand taxi »', () {
      expect(searchIds('taxi'), ['5', '4']);
    });

    test('insensible à la casse', () {
      expect(searchIds('TAXI'), ['5', '4']);
      expect(searchIds('TaXi'), ['5', '4']);
    });

    test('requête vide retourne tout', () {
      expect(searchIds(''), ids(SortOrder.dateDesc));
    });

    test('aucun résultat', () {
      expect(searchIds('avion'), isEmpty);
    });

    test('combine recherche et tri', () {
      final result = applyFilters(
        expenses,
        query: 'taxi',
        sort: SortOrder.dateAsc,
      ).map((e) => e.id).toList();
      expect(result, ['4', '5']);
    });
  });
}
