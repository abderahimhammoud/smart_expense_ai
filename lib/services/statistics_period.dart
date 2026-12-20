import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../models/expense.dart';
import '../utils/formatters.dart';
import 'stats_service.dart';

enum PeriodKind { week, month, year, custom }

// Les bornes sont des jours civils inclusifs, même lors du changement d’heure.
int _days(DateTime start, DateTime end) =>
    DateTime.utc(
      end.year,
      end.month,
      end.day,
    ).difference(DateTime.utc(start.year, start.month, start.day)).inDays +
    1;

class StatisticsPeriod {
  final PeriodKind kind;
  final DateTime start, end;
  StatisticsPeriod._(this.kind, this.start, this.end);
  factory StatisticsPeriod.calendar(PeriodKind kind, DateTime date) {
    final y = date.year, m = date.month;
    switch (kind) {
      case PeriodKind.week:
        final monday = DateTime(y, m, date.day - date.weekday + 1);
        return StatisticsPeriod._(
          kind,
          monday,
          DateUtils.addDaysToDate(monday, 6),
        );
      case PeriodKind.month:
        return StatisticsPeriod._(kind, DateTime(y, m), DateTime(y, m + 1, 0));
      case PeriodKind.year:
        return StatisticsPeriod._(kind, DateTime(y), DateTime(y + 1, 1, 0));
      case PeriodKind.custom:
        throw ArgumentError('Sélectionner les deux dates');
    }
  }
  StatisticsPeriod.custom(DateTimeRange range)
    : this._(
        PeriodKind.custom,
        DateUtils.dateOnly(range.start),
        DateUtils.dateOnly(range.end),
      );
  int get days => _days(start, end);
  int elapsed(DateTime now) => _days(start, now).clamp(0, days);
  String get label => switch (kind) {
    PeriodKind.month => monthLabel(monthKey(start)),
    PeriodKind.year => start.year.toString(),
    _ => dates,
  };
  String get dates => '${formatDate(start)} – ${formatDate(end)}';
  StatisticsPeriod shift(int n) {
    final d = DateUtils.addDaysToDate(start, n * days);
    return switch (kind) {
      PeriodKind.month => StatisticsPeriod.calendar(
        kind,
        DateTime(start.year, start.month + n),
      ),
      PeriodKind.year => StatisticsPeriod.calendar(
        kind,
        DateTime(start.year + n),
      ),
      PeriodKind.week => StatisticsPeriod.calendar(kind, d),
      PeriodKind.custom => StatisticsPeriod._(
        kind,
        d,
        DateUtils.addDaysToDate(d, days - 1),
      ),
    };
  }

  List<Expense> select(List<Expense> all) {
    final until = DateUtils.addDaysToDate(end, 1);
    return all
        .where((e) => !e.date.isBefore(start) && e.date.isBefore(until))
        .toList();
  }
}

typedef TrendPoint = ({
  String label,
  String detail,
  double amount,
  bool upcoming,
});

class PeriodStats {
  final StatisticsPeriod period;
  final List<Expense> expenses;
  final int elapsedDays;
  PeriodStats(this.period, List<Expense> all, DateTime today)
    : expenses = period.select(all),
      elapsedDays = period.elapsed(today);
  late final total = StatsService.total(expenses);
  late final categories = StatsService.topCategories(expenses, expenses.length);
  double get daily => elapsedDays == 0 ? 0 : total / elapsedDays;
  double get average => expenses.isEmpty ? 0 : total / expenses.length;
  // Compare only matching calendar days while a period is in progress.
  ({double current, double baseline, int? days}) comparison(PeriodStats other) {
    if (elapsedDays == period.days) {
      return (current: total, baseline: other.total, days: null);
    }
    final days = math.min(elapsedDays, other.elapsedDays);
    double firstDays(PeriodStats stats) {
      final until = DateUtils.addDaysToDate(stats.period.start, days);
      return stats.expenses
          .where((e) => e.date.isBefore(until))
          .fold<double>(0, (sum, e) => sum + e.amountMad);
    }

    return (current: firstDays(this), baseline: firstDays(other), days: days);
  }

  late final byDay = _dailyTotals();
  Map<DateTime, double> _dailyTotals() {
    final result = <DateTime, double>{};
    for (final e in expenses) {
      result.update(
        DateUtils.dateOnly(e.date.toLocal()),
        (v) => v + e.amountMad,
        ifAbsent: () => e.amountMad,
      );
    }
    return result;
  }

  MapEntry<DateTime, double>? get peak => byDay.isEmpty
      ? null
      : byDay.entries.reduce(
          (a, b) =>
              a.value > b.value || a.value == b.value && a.key.isBefore(b.key)
              ? a
              : b,
        );

  late final points = _points();
  List<TrendPoint> _points() {
    final start = period.start;
    final annual = period.kind == PeriodKind.year;
    final step = period.kind == PeriodKind.month
        ? 7
        : (period.days / 12).ceil();
    final count = annual ? 12 : (period.days / step).ceil();
    final sums = List.filled(count, 0.0);
    for (final day in byDay.entries) {
      final index = annual
          ? day.key.month - 1
          : (_days(start, day.key) - 1) ~/ step;
      sums[index] += day.value;
    }
    return List.generate(count, (i) {
      final a = DateUtils.addDaysToDate(start, i * step);
      final b = DateUtils.addDaysToDate(
        start,
        math.min((i + 1) * step, period.days) - 1,
      );
      final label = annual
          ? '${i + 1}'
          : period.kind == PeriodKind.custom
          ? 'P${i + 1}'
          : a == b
          ? '${a.day}'
          : '${a.day}–${b.day}';
      final detail = annual
          ? monthLabel(monthKey(DateTime(start.year, i + 1)))
          : a == b
          ? formatDate(a)
          : '${formatDate(a)} – ${formatDate(b)}';
      final firstDay = annual ? DateTime(start.year, i + 1) : a;
      return (
        label: label,
        detail: detail,
        amount: sums[i],
        upcoming: sums[i] == 0 && _days(start, firstDay) > elapsedDays,
      );
    });
  }
}

String changeLabel(double current, double reference) {
  if (reference == 0) return 'Sans base de comparaison';
  final pct = (current - reference) / reference * 100;
  return '${pct > 0 ? "+" : ""}${pct.toStringAsFixed(1).replaceAll('.', ',')} %';
}
