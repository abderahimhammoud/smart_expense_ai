import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_expense_ai/models/expense.dart';
import 'package:smart_expense_ai/services/statistics_period.dart';

Expense entry(DateTime date, double amount, [String category = 'Transport']) =>
    Expense(
      id: date.toString(),
      date: date,
      amountMad: amount,
      category: category,
      description: 'Bus',
    );

void main() {
  final feb = StatisticsPeriod.calendar(
    PeriodKind.month,
    DateTime(2024, 2, 12),
  );
  test('Février bissextile et bornes inclusives, même à 23 h 59', () {
    final stats = PeriodStats(feb, [
      entry(DateTime(2024, 3), 50),
      entry(DateTime(2024, 2, 29, 23, 59, 59, 999, 999), 29),
      entry(DateTime(2024, 1, 31), 7),
    ], DateTime(2024, 3));
    expect(stats.elapsedDays, 29);
    expect(stats.daily, 1);
    expect(stats.total, 29);
    expect(stats.expenses, hasLength(1));
    expect(stats.points.map((p) => p.amount), [0, 0, 0, 0, 29]);
    expect(stats.points.last.label, '29');
  });
  test('Passage décembre janvier et retour', () {
    final jan = feb.shift(-1);
    expect(jan.shift(-1).start, DateTime(2023, 12));
    expect(jan.shift(-1).shift(1).end, DateTime(2024, 1, 31));
    expect(feb.shift(12).days, 28);
  });
  test('Moyenne sur les jours écoulés et jour de pointe cumulé', () {
    final stats = PeriodStats(feb, [
      entry(DateTime(2024, 2, 1), 15),
      entry(DateTime(2024, 2, 4), 10),
      entry(DateTime(2024, 2, 4, 16), 15, 'Loisirs'),
    ], DateTime(2024, 2, 10));
    expect(stats.daily, 4);
    expect(stats.average, closeTo(13.3333, .001));
    expect(stats.peak!.key, DateTime(2024, 2, 4));
    expect(stats.peak!.value, 25);
    expect(stats.categories.first.value, 25);
    expect(stats.categories.first.key, 'Transport');
  });
  test('Semaine du lundi au dimanche à cheval sur deux mois', () {
    final week = StatisticsPeriod.calendar(
      PeriodKind.week,
      DateTime(2024, 3, 1),
    );
    expect(week.start, DateTime(2024, 2, 26));
    expect(week.end, DateTime(2024, 3, 3));
    expect(
      PeriodStats(week, [
        entry(DateTime(2024, 3, 1), 9),
      ], week.end).points.map((p) => p.amount),
      [0, 0, 0, 0, 9, 0, 0],
    );
  });
  test('Année ordonnée avec les mois sans opérations', () {
    final year = StatisticsPeriod.calendar(PeriodKind.year, DateTime(2024));
    final stats = PeriodStats(year, [
      entry(DateTime(2024, 12), 5),
      entry(DateTime(2024, 1), 1),
    ], year.end);
    expect(stats.elapsedDays, 366);
    expect(stats.points.map((p) => p.amount), [
      1,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      5,
    ]);
  });
  test(
    'Personnalisée, durée de référence identique et intervalles exhaustifs',
    () {
      final p = StatisticsPeriod.custom(
        DateTimeRange(
          start: DateTime(2023, 12, 21),
          end: DateTime(2024, 1, 10),
        ),
      );
      expect(p.shift(-1).end, DateTime(2023, 12, 20));
      expect(p.shift(-1).days, p.days);
      final stats = PeriodStats(p, [
        for (var i = 0; i < 21; i++) entry(DateTime(2023, 12, 21 + i), 1),
      ], p.end);
      expect(stats.points.length, 11);
      expect(stats.points.last.amount, 1);
      expect(stats.points.fold<double>(0, (s, p) => s + p.amount), 21);
    },
  );
  test('Hausses, baisses, absence de référence et période vide', () {
    expect(changeLabel(120, 100), '+20,0 %');
    expect(changeLabel(75, 100), '-25,0 %');
    expect(changeLabel(0, 100), '-100,0 %');
    expect(changeLabel(50, 0), 'Sans base de comparaison');
    final stats = PeriodStats(feb, [], feb.end);
    expect(stats.daily, 0);
    expect(stats.average, 0);
    expect(stats.peak, isNull);
  });
}
