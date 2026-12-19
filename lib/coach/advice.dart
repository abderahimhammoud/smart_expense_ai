import '../language.dart';

import 'dart:math';

import 'package:smart_expense_ai/coach/allowance.dart';
import 'package:smart_expense_ai/coach/models.dart';
import 'package:smart_expense_ai/models/expense.dart';
import 'package:smart_expense_ai/services/stats_service.dart';
import 'package:smart_expense_ai/utils/formatters.dart';

class AdviceContext {
  final DateTime now;
  final AllowanceInfo info;
  final List<Expense> all;
  final AppLocale locale;
  String tr(String key) => locale.tr(key);
  AdviceContext(
    DateTime date,
    this.info,
    List<Expense> expenses, {
    this.locale = const AppLocale('fr'),
  }) : now = calendarDay(date),
       all = expenses
           .where((e) => !calendarDay(e.date).isAfter(calendarDay(date)))
           .toList();
  late final current = all
      .where((e) => monthKey(e.date) == monthKey(now))
      .toList();
  late final previous = all
      .where(
        (e) =>
            monthKey(e.date) ==
                monthKey(DateTime.utc(now.year, now.month - 1)) &&
            e.date.day <= now.day,
      )
      .toList();
  late final totals = StatsService.totalsByCategory(current);
  int age(Expense e) => now.difference(calendarDay(e.date)).inDays;
}

abstract interface class AdviceRule {
  Iterable<Tip> evaluate(AdviceContext c);
}

class PaceRule implements AdviceRule {
  @override
  Iterable<Tip> evaluate(AdviceContext c) sync* {
    final a = c.info;
    if (a.requiredDailyCut <= 0) return;
    final when = formatDate(a.exceedDate!).substring(0, 5);
    final message = a.spentBeforeToday + a.spentToday >= a.limit!
        ? c.tr('Budget déjà atteint.')
        : fillMessage(
            c.tr('Au rythme actuel vous dépasserez votre budget vers le {0}.'),
            [when],
          );
    yield Tip(
      'R1',
      fillMessage(c.tr('{0} Il faut économiser {1} par jour.'), [
        message,
        formatMad(a.requiredDailyCut),
      ]),
      {'Projection (MAD)': a.projectedEndOfMonth!, 'Budget (MAD)': a.limit!},
      a.requiredDailyCut * a.daysLeft,
      Severity.alert,
      c.now,
    );
  }
}

class GrowthRule implements AdviceRule {
  static const minGrowth = 25, minDelta = 50;
  @override
  Iterable<Tip> evaluate(AdviceContext c) sync* {
    for (final row in StatsService.comparePeriods(c.previous, c.current)) {
      if ((row.deltaPct ?? 0) >= minGrowth && row.delta >= minDelta) {
        yield Tip(
          'R2',
          fillMessage(
            c.tr(
              '{0} en hausse de {1} % sur la même période. Visez le niveau du mois dernier.',
            ),
            [c.tr(row.category), row.deltaPct!.round()],
          ),
          {'Avant (MAD)': row.amountA, 'Maintenant (MAD)': row.amountB},
          row.delta,
          Severity.warning,
          c.now,
          category: row.category,
        );
      }
    }
  }
}

class SmallRule implements AdviceRule {
  static const count = 5, cap = 30, window = 14, share = .3;
  @override
  Iterable<Tip> evaluate(AdviceContext c) sync* {
    final groups = <String, List<Expense>>{};
    for (final e in c.all) {
      if (c.age(e) < window && e.amountMad <= cap) {
        (groups[e.category] ??= []).add(e);
      }
    }
    for (final g in groups.entries) {
      if (g.value.length < count) continue;
      final total = StatsService.total(g.value);
      yield Tip(
        'R3',
        fillMessage(
          c.tr('{0} : {1} petites dépenses = {2}. Essayez d’en éviter 30 %.'),
          [c.tr(g.key), g.value.length, formatMad(total)],
        ),
        {'Jours': window, 'Total (MAD)': total, 'Achats': g.value.length},
        total * share,
        Severity.warning,
        c.now,
        category: g.key,
      );
    }
  }
}

class ConcentrationRule implements AdviceRule {
  static const share = .4;
  @override
  Iterable<Tip> evaluate(AdviceContext c) sync* {
    final total = StatsService.total(c.current);
    for (final g in c.totals.entries) {
      if (g.value > share * total) {
        yield Tip(
          'R4',
          fillMessage(
            c.tr(
              '{0} représente {1} % des dépenses. Examinez les achats facultatifs.',
            ),
            [c.tr(g.key), (100 * g.value / total).round()],
          ),
          {'Catégorie (MAD)': g.value, 'Total (MAD)': total},
          g.value - share * total,
          Severity.info,
          c.now,
          category: g.key,
        );
      }
    }
  }
}

class UnusualRule implements AdviceRule {
  static const minimum = 5, threshold = 3.5, scale = .67448975;
  double median(List<double> xs) {
    xs.sort();
    return (xs[(xs.length - 1) ~/ 2] + xs[xs.length ~/ 2]) / 2;
  }

  @override
  Iterable<Tip> evaluate(AdviceContext c) sync* {
    for (final category in c.totals.keys) {
      final values = c.current
          .where((e) => e.category == category)
          .map((e) => e.amountMad)
          .toList();
      if (values.length < minimum) continue;
      final mid = median(values);
      final mad = median(values.map((x) => (x - mid).abs()).toList());
      final peak = values.last;
      if (scale * (peak - mid) > threshold * mad) {
        yield Tip(
          'R5',
          fillMessage(
            c.tr('{0} : vérifiez cette dépense inhabituelle de {1}.'),
            [c.tr(category), formatMad(peak)],
          ),
          {'Médiane (MAD)': mid, 'Maximum (MAD)': peak},
          peak - mid,
          Severity.warning,
          c.now,
          category: category,
        );
      }
    }
  }
}

class WeekendRule implements AdviceRule {
  static const window = 21, ratio = 1.5;
  @override
  Iterable<Tip> evaluate(AdviceContext c) sync* {
    if (!c.all.any((e) => c.age(e) >= window - 1)) return;
    double weekend = 0, weekday = 0;
    final weeks = <int>{};
    for (final e in c.all) {
      final age = c.age(e);
      if (age >= window) continue;
      weeks.add(age ~/ 7);
      if (e.date.weekday >= 6) {
        weekend += e.amountMad;
      } else {
        weekday += e.amountMad;
      }
    }
    final avg = weekend / 6, base = weekday / 15;
    if (weeks.length == 3 && avg > ratio * base) {
      yield Tip(
        'R6',
        c.tr(
          'Prévoyez un plafond pour le week-end, vos dépenses y sont plus élevées.',
        ),
        {'Week-end (MAD/j)': avg, 'Semaine (MAD/j)': base},
        (avg - base) * 6,
        Severity.info,
        c.now,
      );
    }
  }
}

class PositiveRule implements AdviceRule {
  static const days = 3;
  @override
  Iterable<Tip> evaluate(AdviceContext c) sync* {
    if (c.now.day <= days || c.current.isEmpty || c.info.limit == null) return;
    double saved = 0;
    for (int i = days; i > 0; i--) {
      final before = StatsService.total(
        c.current.where((e) => c.age(e) > i).toList(),
      );
      final target =
          max(0, c.info.limit! - before - c.info.fixedRemaining) /
          (c.info.daysLeft + i);
      final spent = StatsService.total(
        c.current.where((e) => c.age(e) == i).toList(),
      );
      if (spent >= target) return;
      saved += target - spent;
    }
    yield Tip(
      'R7',
      fillMessage(
        c.tr('Bravo, {0} économisés sur les trois derniers jours !'),
        [formatMad(saved)],
      ),
      {'Jours': days, 'Écart (MAD)': saved},
      saved,
      Severity.info,
      c.now,
    );
  }
}

class NoBudgetRule implements AdviceRule {
  @override
  Iterable<Tip> evaluate(AdviceContext c) sync* {
    if (c.info.limit == null) {
      yield Tip(
        'R8',
        c.tr('Définissez votre budget dans les paramètres.'),
        {'Jours restants': c.info.daysLeft},
        0,
        Severity.alert,
        c.now,
      );
    }
  }
}

class TipHistory {
  final Map<String, String> until;
  TipHistory([Map<String, String>? data]) : until = data ?? {};
  void hide(Tip tip, DateTime now, {required bool snooze}) {
    until[tip.id] =
        (snooze
                ? calendarDay(now).add(const Duration(days: 3))
                : DateTime.utc(now.year, now.month + 1))
            .toIso8601String();
  }

  bool hidden(Tip tip, DateTime now) {
    final end = DateTime.tryParse(until[tip.id] ?? '');
    return end != null && calendarDay(now).isBefore(end);
  }
}

class AdviceEngine {
  final List<AdviceRule> rules;
  AdviceEngine({List<AdviceRule>? rules})
    : rules =
          rules ??
          [
            PaceRule(),
            GrowthRule(),
            SmallRule(),
            ConcentrationRule(),
            UnusualRule(),
            WeekendRule(),
            PositiveRule(),
            NoBudgetRule(),
          ];
  List<Tip> suggest(AdviceContext c, TipHistory history) {
    final tips = <String, Tip>{};
    for (final rule in rules) {
      for (final tip in rule.evaluate(c)) {
        if (!history.hidden(tip, c.now)) tips[tip.id] = tip;
      }
    }
    final sorted = tips.values.toList()
      ..sort((a, b) {
        final severity = b.severity.index.compareTo(a.severity.index);
        return severity != 0
            ? severity
            : b.estimatedSavingMad.compareTo(a.estimatedSavingMad);
      });
    return sorted.take(3).toList();
  }
}
