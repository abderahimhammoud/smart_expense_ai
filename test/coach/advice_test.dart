import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smart_expense_ai/coach/advice.dart';
import 'package:smart_expense_ai/coach/allowance.dart';
import 'package:smart_expense_ai/coach/settings.dart';
import 'package:smart_expense_ai/models/expense.dart';
import 'package:smart_expense_ai/services/storage_service.dart';

import 'fixture.dart';

AdviceContext contextFor(List<Expense> items, {double? limit = 1800}) =>
    AdviceContext(
      now,
      AllowanceCalculator.calculate(now: now, limit: limit, expenses: items),
      items,
    );
void main() {
  final few = List.generate(5, (i) => item(30, 16 + i));
  final weekend = [
    item(80, 19),
    item(80, 12),
    item(80, 5),
    item(5, 31, month: 3),
  ];
  final cases = <AdviceRule, (AdviceContext, AdviceContext)>{
    PaceRule(): (contextFor([item(1300, 1)]), contextFor([item(1200, 1)])),
    GrowthRule(): (
      contextFor([item(200, 1, month: 3), item(250, 1)]),
      contextFor([item(200, 1, month: 3), item(249, 1)]),
    ),
    SmallRule(): (contextFor(few), contextFor(few.skip(1).toList())),
    ConcentrationRule(): (
      contextFor(few),
      contextFor([
        item(40, 1),
        item(30, 2, category: 'Santé'),
        item(30, 3, category: 'Études'),
      ]),
    ),
    UnusualRule(): (contextFor([...few, item(200, 1)]), contextFor(few)),
    WeekendRule(): (contextFor(weekend), contextFor(weekend.take(3).toList())),
    PositiveRule(): (contextFor(few), contextFor([item(500, 19)])),
    NoBudgetRule(): (contextFor([], limit: null), contextFor([])),
  };
  for (final entry in cases.entries) {
    test(
      '${entry.key.runtimeType} triggers',
      () => expect(
        entry.key.evaluate(entry.value.$1).single.evidence,
        isNotEmpty,
      ),
    );
    test(
      '${entry.key.runtimeType} below threshold',
      () => expect(entry.key.evaluate(entry.value.$2), isEmpty),
    );
  }
  test('severity, saving and cap', () {
    final tips = AdviceEngine().suggest(
      contextFor([...few, item(1400, 1)]),
      TipHistory(),
    );
    expect(tips.map((e) => e.ruleId), ['R1', 'R5', 'R3']);
    expect(tips.last.estimatedSavingMad, 45);
  });
  test(
    'dedupe',
    () => expect(
      AdviceEngine(rules: [SmallRule(), SmallRule()])
          .suggest(contextFor(few), TipHistory()),
      hasLength(1),
    ),
  );
  for (final snooze in [true, false]) {
    test('persist suppression snooze=$snooze', () async {
      SharedPreferences.setMockInitialValues({});
      final tip = SmallRule().evaluate(contextFor(few)).single;
      await CoachSettingsProvider(StorageService())
          .hide(tip, now, snooze: snooze);
      final settings = CoachSettingsProvider(StorageService());
      await settings.load();
      expect(settings.history.hidden(tip, DateTime.utc(2026, 4, 22)), isTrue);
      expect(settings.history.hidden(tip, DateTime.utc(2026, 4, 23)), !snooze);
      expect(settings.history.hidden(tip, DateTime.utc(2026, 5)), isFalse);
    });
  }
}
