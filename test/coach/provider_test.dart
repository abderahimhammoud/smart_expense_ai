import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smart_expense_ai/coach/models.dart';
import 'package:smart_expense_ai/coach/provider.dart';
import 'package:smart_expense_ai/coach/settings.dart';
import 'package:smart_expense_ai/providers/expense_provider.dart';
import 'package:smart_expense_ai/providers/budget_provider.dart';
import 'package:smart_expense_ai/services/storage_service.dart';

import 'fixture.dart';

void main() {
  late CoachSettingsProvider settings;
  late ExpenseProvider expenses;
  late BudgetProvider budgets;
  late CoachProvider coach;
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    settings = CoachSettingsProvider(StorageService());
    expenses = ExpenseProvider();
    budgets = BudgetProvider()..setLimit('2026-04', 1800);
    coach = CoachProvider(expenses, budgets, settings, clock: () => now);
  });
  tearDown(() => coach.dispose());
  test(
    'A category warning respects daily and profile limits and mute',
    () async {
      await budgets.setCategoryLimit('2026-04', 'Transport', 100);
      coach.refresh();
      expenses.add(item(80, 20));
      coach.refresh();
      expect(coach.categoryAlert, isTrue);
      expect(coach.alerts, 1);
      expenses.add(item(15, 20));
      coach.refresh();
      expect(coach.alerts, 1);
      await settings.enableAlerts(false);
      final loaded = CoachSettingsProvider(StorageService());
      await loaded.load();
      expect(loaded.alertsEnabled, isFalse);
      expect(loaded.alerted(now, null), isTrue);
      expect(loaded.alerted(now, 'another'), isFalse);
      await settings.clear();
      await settings.enableAlerts(false);
      expenses.add(item(200, 20));
      coach.refresh();
      expect(coach.alerts, 1);
    },
  );
  test(
    'Purchase follow-ups accept a new amount only within a purchase thread',
    () async {
      await coach.ask('Puis-je acheter ?');
      expect(coach.messages.last.text, contains('Précisez'));
      await coach.ask('Et 70,50 ?');
      expect(coach.messages.last.text, purchaseText(coach.info, 70.50));
      await coach.ask('٢٥');
      expect(coach.messages.last.text, purchaseText(coach.info, 25));
      coach.resetConversation();
      await coach.ask('70');
      expect(coach.messages.last.text, contains('suggestions'));
    },
  );
  test('debounce additions, deletions and limit changes', () async {
    expenses.add(item(1200, 1));
    expect(coach.loading, isTrue);
    expect(coach.info.available, 1800);
    await Future<void>.delayed(const Duration(milliseconds: 350));
    expect(coach.info.available, 600);
    expenses.delete(expenses.all.first.id);
    budgets.setLimit('2026-04', 2000);
    await Future<void>.delayed(const Duration(milliseconds: 350));
    expect(coach.info.available, 2000);
  });
  test('one alert per day', () async {
    expenses.add(item(200, 20));
    coach.refresh();
    expect(coach.alerts, 1);
    expenses.delete(expenses.all.first.id);
    coach.refresh();
    expenses.add(item(220, 20));
    coach.refresh();
    expect(coach.alerts, 1);
  });
  test('chat and clear', () async {
    for (int i = 0; i < 15; i++) {
      coach.ask('today');
    }
    expect(coach.messages.length, 20);
    expect(coach.messages.last.text, contains('163 MAD'));
    expect(coach.lastSource, Source.offline);
    await coach.clear();
    expect(coach.messages, isEmpty);
  });
  test('saved charges and monthly override', () async {
    await settings.put(const FixedCost('rent', 'Loyer', 500));
    coach.refresh();
    expect(coach.info.fixedRemaining, 500);
    await settings.setPaid('rent', '2026-04', true);
    final loaded = CoachSettingsProvider(StorageService());
    await loaded.load();
    expect(loaded.costs.single.amountMad, 500);
    expect(loaded.paidFor('2026-04'), {'rent'});
    expect(loaded.paidFor('2026-05'), isEmpty);
  });
}
