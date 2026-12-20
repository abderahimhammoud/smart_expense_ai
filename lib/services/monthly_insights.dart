import 'dart:math' as math;

import '../models/expense.dart';

class MonthSample {
  MonthSample(this.month);
  final DateTime month;
  int count = 0, cents = 0, fullCents = 0;
  double get total => cents / 100;
  double get average => count == 0 ? 0 : total / count;
}

double _median(Iterable<num> source) {
  final values = source.toList()..sort();
  final mid = values.length ~/ 2;
  return (values[mid] + values[(values.length - 1) ~/ 2]) / 2;
}

class CategoryInsight {
  CategoryInsight(this.category, this.samples, this.limit, this.daysLeft);
  final String category;
  final List<MonthSample> samples;
  final double? limit;
  final int daysLeft;
  MonthSample get current => samples.last;
  Iterable<MonthSample> get history =>
      samples.take(3).where((m) => m.count > 0);
  // Missing observations are not evidence of zero spending.
  double? get baseline => history.length < 2
      ? null
      : _median(history.map((m) => m.cents)).round() / 100;
  double? get delta => baseline == null
      ? null
      : (current.cents - (baseline! * 100).round()) / 100;
  double get typicalCount => _median(history.map((m) => m.count));
  double get typicalAverage => _median(history.map((m) => m.average));
  bool get moreOften => current.count > typicalCount;
  bool get moreExpensive => current.average > typicalAverage + .005;
  double? get suggestedLimit {
    if (limit != null || daysLeft == 0) return null;
    final months = samples.take(3).where((m) => m.fullCents > 0);
    if (months.length < 2) return null;
    final target = _median(months.map((m) => m.fullCents)).round() / 100;
    return target > current.total && target <= 100000 ? target : null;
  }

  double? get allowance {
    final cap = limit ?? suggestedLimit;
    if (cap == null || daysLeft == 0) return null;
    return math.max(0, ((cap * 100).round() - current.cents) ~/ daysLeft) / 100;
  }

  bool get atRisk => limit != null && current.total >= limit! * .8;
}

class MonthlyInsights {
  MonthlyInsights(
    List<Expense> expenses,
    DateTime selected,
    DateTime today,
    Map<String, double> limits,
  ) {
    final start = DateTime(selected.year, selected.month);
    final last = DateTime(start.year, start.month + 1, 0);
    if (start.isAfter(today)) {
      end = last;
      return;
    }
    final active = start.year == today.year && start.month == today.month;
    final days = active ? today.day : last.day;
    end = DateTime(start.year, start.month, days);
    final months = [
      for (var i = 3; i >= 0; i--) DateTime(start.year, start.month - i),
    ];
    final grouped = <String, CategoryInsight>{};
    for (final expense in expenses) {
      final date = expense.date.toLocal();
      final index =
          (date.year - start.year) * 12 + date.month - start.month + 3;
      if (index < 0 || index > 3 || index == 3 && date.day > days) continue;
      final name = expense.category;
      final item = grouped.putIfAbsent(
        name,
        () => CategoryInsight(
          name,
          months.map(MonthSample.new).toList(),
          limits[name],
          active ? last.day - days + 1 : 0,
        ),
      );
      final sample = item.samples[index];
      final amount = (expense.amountMad * 100).round();
      sample.fullCents += amount;
      if (days == last.day || date.day <= days) {
        sample.count++;
        sample.cents += amount;
      }
    }
    partial = active && days < last.day;
    categories.addAll(grouped.values.where((e) => e.current.count > 0));
    categories.sort((a, b) {
      if (a.atRisk != b.atRisk) return a.atRisk ? -1 : 1;
      final change = (b.delta ?? 0).compareTo(a.delta ?? 0);
      if (change != 0) return change;
      final total = b.current.cents.compareTo(a.current.cents);
      return total != 0 ? total : a.category.compareTo(b.category);
    });
  }
  final categories = <CategoryInsight>[];
  bool partial = false;
  late final DateTime end;
}
