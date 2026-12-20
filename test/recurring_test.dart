import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smart_expense_ai/language.dart';
import 'package:smart_expense_ai/coach/models.dart';
import 'package:smart_expense_ai/models/expense.dart';
import 'package:smart_expense_ai/providers/expense_provider.dart';
import 'package:smart_expense_ai/providers/recurring_provider.dart';
import 'package:smart_expense_ai/repositories/expense_repository.dart';
import 'package:smart_expense_ai/screens/recurring_screen.dart';
import 'package:smart_expense_ai/services/storage_service.dart';

class _Store extends ExpenseRepository {
  final rows = <String, List<Expense>>{};
  bool fail = false;
  @override
  Future<void> add(String userId, Expense expense) async {
    if (fail) throw StateError('disk');
    (rows[userId] ??= []).add(expense);
  }

  @override
  Future<void> delete(String userId, String expenseId) async {
    rows[userId]?.removeWhere((entry) => entry.id == expenseId);
  }

  @override
  Future<List<Expense>> getAll(String userId) async => rows[userId] ?? [];
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final rent = MonthlyBill(
    'a',
    'Loyer',
    400,
    'Logement',
    DateTime(2028, 1, 31),
  );
  late _Store store;
  late ExpenseProvider expenses;
  late RecurringProvider bills;
  late DateTime now;
  late List<MethodCall> calls;
  var granted = true;
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    calls = [];
    granted = true;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(RecurringProvider.channel, (call) async {
          calls.add(call);
          return call.method != 'request' || granted;
        });
    now = DateTime(2028, 1, 28);
    store = _Store();
    expenses = ExpenseProvider(repository: store, userId: 'A');
    bills = RecurringProvider(
      expenses,
      StorageService(),
      AppLanguage(),
      clock: () => now,
    );
    await bills.load();
  });
  test(
    'A manual payment can settle one bill and reopens on deletion',
    () async {
      await bills.put(rent);
      await bills.put(MonthlyBill('b', 'Autre', 400, 'Logement', rent.first));
      final payment = Expense(
        id: 'manual',
        description: 'Maison',
        amountMad: 400,
        date: now,
        category: 'Logement',
      );
      await expenses.commit(after: payment);
      final due = bills.upcoming.first;
      expect(bills.candidates(due).single.id, payment.id);
      await bills.link(due, payment);
      await bills.load();
      expect(bills.outstanding, 400);
      expect(expenses.all, hasLength(1));
      expect(bills.candidates(bills.upcoming.first), isEmpty);
      await expenses.commit(before: payment);
      expect(bills.outstanding, 800);
    },
  );
  tearDown(() {
    bills.dispose();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(RecurringProvider.channel, null);
  });
  test('Day 31 clamps in February without shifting March', () {
    expect(rent.due(DateTime(2027, 2)), DateTime(2027, 2, 28));
    expect(rent.due(DateTime(2028, 2)), DateTime(2028, 2, 29));
    expect(rent.due(DateTime(2028, 3)), DateTime(2028, 3, 31));
  });
  test(
    'Same-day reminders merge and paid months disappear from the calendar',
    () async {
      final other = MonthlyBill(
        'b',
        'Internet',
        250,
        'Communication',
        rent.first,
      );
      await bills.put(rent);
      await bills.put(other);
      expect(bills.reminderDates().where((d) => d == 20280131), hasLength(1));
      await bills.record(bills.upcoming.first);
      expect(bills.reminderDates(), contains(20280131));
      await bills.record(bills.upcoming.first);
      expect(bills.reminderDates(), isNot(contains(20280131)));
      expect(bills.outstanding, 0);
      await bills.load();
      expect(bills.upcoming.every((e) => e.date.month == 2), isTrue);
    },
  );
  test('Upcoming payments are never posted automatically and skip survives switching profiles', () async {
    await bills.put(rent);
    expect(bills.reminderDates().take(4), [
      20280128,
      20280131,
      20280226,
      20280229,
    ]);
    await bills.skip(bills.upcoming.single);
    expect(bills.upcoming.single.date, DateTime(2028, 2, 29));
    expect(expenses.all, isEmpty);
    await expenses.loadForUser('B');
    await bills.load();
    expect(bills.upcoming, isEmpty);
    await expenses.loadForUser('A');
    await bills.load();
    expect(bills.upcoming.single.date, DateTime(2028, 2, 29));
  });
  test(
    'Failed writes, repeated taps, deletion and undo preserve one occurrence',
    () async {
      await bills.put(rent);
      final due = bills.upcoming.single;
      store.fail = true;
      await expectLater(bills.record(due), throwsStateError);
      expect(bills.upcoming.single.id, due.id);
      store.fail = false;
      final saved = bills.record(due);
      await expectLater(bills.record(due), throwsStateError);
      await saved;
      await expectLater(bills.record(due), throwsStateError);
      final payment = expenses.all.single;
      expect(payment.date, now);
      expect(bills.upcoming.single.date, DateTime(2028, 2, 29));
      await expenses.commit(before: payment);
      expect(bills.upcoming.single.id, due.id);
      await expenses.commit(after: payment);
      expect(bills.upcoming.single.id, isNot(due.id));
      await bills.remove(rent);
      expect(expenses.all.single, payment);
    },
  );
  test(
    'Android reminders require permission and contain no payment data',
    () async {
      await bills.put(rent);
      granted = false;
      await expectLater(bills.enable(true), throwsStateError);
      expect(bills.notifications, isFalse);
      granted = true;
      await bills.enable(true);
      final args = calls.last.arguments as Map;
      expect(args['dates'], contains(20280131));
      expect(args.keys, unorderedEquals(['title', 'body', 'dates']));
      expect(args.toString(), isNot(contains('Loyer')));
      expenses.clearUser();
      expect(calls.last.arguments['dates'], isEmpty);
    },
  );
  test(
    'Missed months remain reserved without duplicating a Coach estimate',
    () async {
      now = DateTime(2028, 2, 1);
      await bills.put(rent);
      expect(bills.outstanding, 800);
      expect(bills.otherCosts(const [FixedCost('1', 'LOYER', 400)]), isEmpty);
      await bills.skip(bills.upcoming.first);
      expect(bills.outstanding, 400);
      await bills.record(bills.upcoming.single);
      expect(bills.outstanding, 0);
    },
  );
  testWidgets('Adding a bill, cancelling and confirming a payment', (t) async {
    // Create the write queues in the widget test clock's zone.
    final expenses = ExpenseProvider(repository: store, userId: 'A');
    final bills = RecurringProvider(
      expenses,
      StorageService(),
      AppLanguage(),
      clock: () => now,
    );
    await bills.load();
    await t.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => bills,
        child: const MaterialApp(home: RecurringScreen()),
      ),
    );
    Future<void> tap(String text) async {
      final finder = find.text(text);
      await t.ensureVisible(finder);
      await t.pumpAndSettle();
      await t.tap(finder);
      await t.pumpAndSettle();
    }

    await tap('Ajouter une échéance');
    await t.enterText(find.byType(TextFormField).first, 'Internet');
    await t.enterText(find.byType(TextFormField).last, '١٩٩٫٩٠');
    await tap('Enregistrer');
    expect(bills.upcoming.single.bill.amount, 199.90);
    await tap('Paiement effectué');
    await tap('Annuler');
    expect(expenses.all, isEmpty);
    await tap('Paiement effectué');
    await tap('Enregistrer');
    expect(expenses.all.single.description, 'Internet');
    expect(bills.upcoming.single.date, DateTime(2028, 2, 28));
    await t.pumpWidget(const SizedBox());
  });
}
