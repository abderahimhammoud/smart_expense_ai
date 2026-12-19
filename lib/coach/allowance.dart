import '../language.dart';

import 'dart:math';

import 'package:smart_expense_ai/models/expense.dart';
import 'package:smart_expense_ai/services/classifier_service.dart';
import 'package:smart_expense_ai/utils/formatters.dart';
import 'package:smart_expense_ai/coach/models.dart';

DateTime calendarDay(DateTime d) => DateTime.utc(d.year, d.month, d.day);

class AllowanceCalculator {
  static AllowanceInfo calculate({
    required DateTime now,
    required double? limit,
    required List<Expense> expenses,
    List<FixedCost> costs = const [],
    Set<String> paid = const {},
  }) {
    final days = DateTime.utc(now.year, now.month + 1, 0).day;
    final left = days - now.day + 1;
    double before = 0, today = 0;
    final names = <String>[];
    final month = monthKey(now);
    for (final e in expenses) {
      if (monthKey(e.date) != month || e.date.day > now.day) continue;
      names.add(normalize(e.description));
      if (e.date.day == now.day) {
        today += e.amountMad;
      } else {
        before += e.amountMad;
      }
    }
    double fixed = 0;
    for (final c in costs) {
      final name = normalize(c.name);
      if (!paid.contains(c.id) &&
          !(name.isNotEmpty && names.any((s) => s.contains(name)))) {
        fixed += c.amountMad;
      }
    }
    final available = (limit ?? 0.0) - before - fixed;
    final mode = limit == null
        ? CoachMode.noBudget
        : available <= 0
        ? CoachMode.overBudget
        : left == 1
        ? CoachMode.lastDay
        : names.isEmpty
        ? CoachMode.emptyMonth
        : CoachMode.normal;
    final rate = (before + today) / now.day;
    final projection = names.isEmpty ? null : rate * days;
    final reach = limit != null && rate > 0 && rate * days >= limit
        ? (limit / rate).ceil()
        : null;
    return AllowanceInfo(
      mode: mode,
      limit: limit,
      spentBeforeToday: before,
      spentToday: today,
      fixedRemaining: fixed,
      available: available,
      daysInMonth: days,
      daysLeft: left,
      dailyAllowance: max(0, available) / left,
      projectedEndOfMonth: projection,
      exceedDate: reach == null ? null : DateTime(now.year, now.month, reach),
      requiredDailyCut: limit == null || projection == null
          ? 0
          : max(0, (projection - limit) / left),
    );
  }
}

enum Verdict { ok, tight, notRecommended, noBudget }

typedef Purchase = ({
  Verdict verdict,
  double leftToday,
  double? tomorrow,
  String text,
});

class AffordChecker {
  final AllowanceInfo info;
  const AffordChecker(this.info);
  Purchase canAfford(
    double amount, {
    AppLocale locale = const AppLocale('fr'),
  }) {
    if (!amount.isFinite || amount <= 0) throw ArgumentError.value(amount);
    final a = info;
    if (a.limit == null) {
      return (
        verdict: Verdict.noBudget,
        leftToday: 0.0,
        tomorrow: null,
        text: locale.tr('Définissez un budget mensuel.'),
      );
    }
    final left = a.leftToday - amount;
    final days = a.daysLeft - 1;
    final next = days == 0 ? null : max(0, a.remaining - amount) / days;
    final verdict = a.remaining < amount
        ? Verdict.notRecommended
        : left >= 0
        ? Verdict.ok
        : next == null ||
              next <= a.dailyAllowance * .8 ||
              amount > 2 * a.dailyAllowance
        ? Verdict.notRecommended
        : Verdict.tight;
    final text = next == null
        ? locale.tr('Dernier jour du mois.')
        : fillMessage(
            locale.tr(
              'Cela fait passer votre budget quotidien de {0} à {1} MAD pour les {2} prochains jours.',
            ),
            [a.dailyAllowance.floor(), next.floor(), days],
          );
    return (verdict: verdict, leftToday: left, tomorrow: next, text: text);
  }
}
