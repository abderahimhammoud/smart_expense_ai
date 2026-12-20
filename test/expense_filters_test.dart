import 'package:flutter/material.dart';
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

  group('applyFilters — catégorie et période (M3-07)', () {
    List<String> categoryIds(String? category) =>
        applyFilters(expenses, category: category).map((e) => e.id).toList();

    List<String> rangeIds(DateTimeRange range) =>
        applyFilters(expenses, range: range).map((e) => e.id).toList();

    test('filtre par catégorie', () {
      expect(categoryIds('Transport'), ['5', '4', '1']);
      expect(categoryIds('Alimentation'), ['2']);
      expect(categoryIds('Loisirs'), isEmpty);
    });

    test('catégorie vide ou nulle retourne tout', () {
      expect(categoryIds(null), ids(SortOrder.dateDesc));
      expect(categoryIds(''), ids(SortOrder.dateDesc));
    });

    test('filtre par période (mois de décembre 2026)', () {
      expect(rangeIds(monthRange(DateTime(2026, 12, 15))), [
        '2',
        '5',
        '4',
        '3',
      ]);
    });

    test('la date de fin de la plage est incluse', () {
      final range = DateTimeRange(
        start: DateTime(2026, 12, 9),
        end: DateTime(2026, 12, 10),
      );
      expect(rangeIds(range), ['2', '5']);
    });

    test('monthRange couvre tout le mois', () {
      final range = monthRange(DateTime(2026, 2, 10));
      expect(range.start, DateTime(2026, 2, 1));
      expect(range.end.day, 28);
      expect(range.end.hour, 23);
      expect(range.end.minute, 59);
    });

    test('previousMonthRange retourne le mois précédent', () {
      final range = previousMonthRange(DateTime(2026, 1, 15));
      expect(range.start, DateTime(2025, 12, 1));
      expect(range.end.year, 2025);
      expect(range.end.month, 12);
      expect(range.end.day, 31);
    });

    test('T14 : catégorie + période + recherche combinées', () {
      final local = [
        Expense(
          id: 'a',
          description: 'Bus',
          category: 'Transport',
          date: DateTime(2026, 11, 15),
          amountMad: 10,
        ),
        Expense(
          id: 'b',
          description: 'Taxi',
          category: 'Transport',
          date: DateTime(2026, 12, 5),
          amountMad: 40,
        ),
        Expense(
          id: 'c',
          description: 'Bus',
          category: 'Alimentation',
          date: DateTime(2026, 11, 20),
          amountMad: 5,
        ),
        Expense(
          id: 'd',
          description: 'Train',
          category: 'Transport',
          date: DateTime(2026, 11, 2),
          amountMad: 150,
        ),
      ];

      final result = applyFilters(
        local,
        query: 'bus',
        category: 'Transport',
        range: monthRange(DateTime(2026, 11, 1)),
      );

      expect(result.map((e) => e.id).toList(), ['a']);
      expect(result.length, 1);
    });

    test('ne modifie pas la liste source avec catégorie et période', () {
      final copy = List<Expense>.from(expenses);
      applyFilters(
        expenses,
        category: 'Transport',
        range: monthRange(DateTime(2026, 12, 1)),
        sort: SortOrder.amountAsc,
      );
      expect(expenses, copy);
    });
  });
}
