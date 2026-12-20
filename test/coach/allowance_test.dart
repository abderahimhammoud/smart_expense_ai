import 'package:flutter_test/flutter_test.dart';
import 'package:smart_expense_ai/coach/models.dart';
import 'package:smart_expense_ai/coach/allowance.dart';

import 'fixture.dart';

void main() {
  AllowanceInfo calc({
    double? limit = 1800,
    double before = 1200,
    double today = 0,
    int day = 20,
    List<FixedCost> costs = const [],
    Set<String> paid = const {},
  }) => AllowanceCalculator.calculate(
    now: DateTime.utc(2026, 4, day),
    limit: limit,
    expenses: [
      if (before > 0) item(before, 1),
      if (today > 0) item(today, day),
    ],
    costs: costs,
    paid: paid,
  );
  const rent = FixedCost('a', 'Loyer', 300);
  test('A', () {
    final a = calc();
    expect(a.daysLeft, 11);
    expect(a.available, 600);
    expect(a.dailyAllowance, closeTo(54.545, .001));
    expect(a.dailyAllowance.floor(), 54);
  });
  test('B', () {
    expect(calc(costs: [rent]).dailyAllowance.floor(), 27);
  });
  test('C', () {
    final a = calc(before: 1900);
    expect(a.mode, CoachMode.overBudget);
    expect(a.dailyAllowance, 0);
    expect(a.excess, 100);
  });
  test('D', () {
    final a = calc(before: 1720, day: 30);
    expect(a.daysLeft, 1);
    expect(a.dailyAllowance, 80);
    expect(a.mode, CoachMode.lastDay);
  });
  test('E', () => expect(calc(today: 20).leftToday, closeTo(34.545, .001)));
  test('F', () => expect(calc(limit: null).mode, CoachMode.noBudget));
  test('G', () {
    final a = calc(before: 0);
    expect(a.mode, CoachMode.emptyMonth);
    expect(a.dailyAllowance, 1800 / 11);
    expect(a.projectedEndOfMonth, isNull);
  });
  test(
    'A partial description and different amount cannot settle a charge',
    () => expect(
      calc(costs: [const FixedCost('b', 'CAFE', 10)]).fixedRemaining,
      10,
    ),
  );
  test('One matching expense covers only one identical charge', () {
    expect(
      calc(
        before: 10,
        costs: [
          const FixedCost('b', 'Cafe fictif', 10),
          const FixedCost('c', 'Cafe fictif', 10),
        ],
      ).fixedRemaining,
      10,
    );
  });
  test(
    'manual payment',
    () => expect(calc(costs: [rent], paid: {'a'}).fixedRemaining, 0),
  );
  test('updated limit', () => expect(calc(limit: 2000).available, 800));
  test('add today', () => expect(calc(today: 40).spentToday, 40));
  test(
    'delete today',
    () => expect(calc().leftToday, calc(today: 40).leftToday + 40),
  );
  for (final d in [DateTime(2024, 2), DateTime.utc(2025, 1)]) {
    test(
      'month length $d',
      () => expect(
        AllowanceCalculator.calculate(
          now: d,
          expenses: [],
          limit: 100,
        ).daysLeft,
        d.month == 2 ? 29 : 31,
      ),
    );
  }
  test('calendar boundaries', () {
    final a = AllowanceCalculator.calculate(
      now: now,
      limit: 100,
      expenses: [
        item(10, 19).copyWith(date: DateTime(2026, 4, 19, 23, 59)),
        item(20, 20),
        item(30, 21),
        item(50, 20, month: 3),
      ],
    );
    expect(a.spentBeforeToday, 10);
    expect(a.spentToday, 20);
  });
  test('projection', () {
    final a = calc(before: 1400);
    expect(a.projectedEndOfMonth, 2100);
    expect(a.exceedDate?.day, 26);
    expect(a.requiredDailyCut, 300 / 11);
  });
  test('purchase example', () {
    final p = AffordChecker(calc()).canAfford(150);
    expect(p.leftToday, closeTo(-95.45, .01));
    expect(p.tomorrow, 45);
    expect(p.verdict, Verdict.notRecommended);
    expect(p.text, contains('54 à 45 MAD pour les 10 prochains jours'));
  });
  test(
    'ok',
    () => expect(AffordChecker(calc()).canAfford(30).verdict, Verdict.ok),
  );
  test(
    'tight',
    () => expect(AffordChecker(calc()).canAfford(60).verdict, Verdict.tight),
  );
  test(
    'last day',
    () => expect(AffordChecker(calc(day: 30)).canAfford(700).tomorrow, isNull),
  );
  test(
    'over budget',
    () => expect(
      AffordChecker(calc(before: 1900)).canAfford(1).verdict,
      Verdict.notRecommended,
    ),
  );
}
