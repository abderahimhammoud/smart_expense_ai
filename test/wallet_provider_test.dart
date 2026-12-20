import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smart_expense_ai/providers/expense_provider.dart';
import 'package:smart_expense_ai/providers/rules_provider.dart';
import 'package:smart_expense_ai/services/storage_service.dart';
import 'package:smart_expense_ai/wallet_capture/capture_provider.dart';
import 'package:smart_expense_ai/wallet_capture/models.dart';

import 'fixtures/fake_capture_service.dart';
import 'fixtures/wallet_notifications.dart';

void main() {
  late FakeNotificationCaptureService service;
  late ExpenseProvider expenses;
  late CaptureProvider p;
  late DateTime clock;
  CaptureProvider create({bool flag = true}) => CaptureProvider(
    featureEnabled: flag,
    service: service,
    expenses: expenses,
    rules: RulesProvider(),
    storage: StorageService(),
    clock: () => clock,
  );
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    clock = now;
    service = FakeNotificationCaptureService();
    expenses = ExpenseProvider();
    p = create();
    await p.initialize();
    expect(p.enabled, false);
    await p.configure(enable: true);
  });
  test('Wallet history and activation stay with the selected profile', () async {
    expenses = ExpenseProvider(userId: 'A');
    final first = create();
    await first.switchProfile('A');
    expect(first.enabled, isFalse);
    await first.configure(enable: true, auto: false);
    service.queue.add(notice(paid));
    await first.sync();
    expect(first.items, hasLength(1));
    await first.switchProfile(null);
    expect(first.items, isEmpty);
    expenses = ExpenseProvider(userId: 'B');
    final second = create();
    await second.switchProfile('B');
    expect(second.enabled, isFalse);
    expect(second.items, isEmpty);
    await first.switchProfile('A');
    expect(first.enabled, isTrue);
    expect(first.items, hasLength(1));
  });
  test('disabled flag never drains', () async {
    final off = create(flag: false);
    service.queue.add(notice(paid));
    await off.initialize();
    await off.configure(enable: true);
    await off.sync();
    expect(service.queue, hasLength(1));
    expect(service.drains, 0);
  });
  test('replayed event and concurrent sync import once', () async {
    service.queue.addAll([notice(taxi), notice(taxi)]);
    await Future.wait([p.sync(), p.sync()]);
    expect(expenses.all.single.category, 'Transport');
    expect(p.forExpense(expenses.all.single.id)!.reviewed, false);
    expect(p.items.single.status, CaptureStatus.autoAdded);
    expect(service.drains, 1);
  });
  test('manual amount within one cent and ten minutes', () async {
    service.queue.add(notice(paid));
    await p.sync();
    final original = expenses.all.single;
    await p.clearAll();
    expenses.update(
      original.copyWith(
        amountMad: 25.01,
        date: now.subtract(const Duration(minutes: 10)),
      ),
    );
    await p.sync();
    service.queue.add(notice(paid, key: 'next'));
    await p.sync();
    expect(p.items.single.status, CaptureStatus.duplicate);
    expect(expenses.all, hasLength(1));
  });
  for (final message in [refund, withdrawal, foreign]) {
    test(
      'review required ${[refund, withdrawal, foreign].indexOf(message)}',
      () async {
        service.queue.add(notice(message));
        await p.sync();
        expect(expenses.all, isEmpty);
        expect(p.items.single.status, CaptureStatus.pendingReview);
        if (message == foreign) {
          await p.configure(currency: 'EUR', rate: 12);
          expect(p.draft(p.items.single.event).amountMad, 150);
        }
      },
    );
  }
  test('pause, manual review, persistence and repeated accept', () async {
    await p.configure(auto: false, pause: true);
    service.queue.add(notice(paid));
    await p.sync();
    expect(p.items, isEmpty);
    await p.configure(pause: false);
    expect(p.items.single.status, CaptureStatus.pendingReview);
    final item = p.items.single;
    await p.review(item);
    await p.review(item);
    final restored = create();
    await restored.initialize();
    expect(restored.items.single.reviewed, true);
    expect(
      restored.forExpense(expenses.all.single.id)!.status,
      CaptureStatus.accepted,
    );
  });
  test('clear keeps expenses and deletes metadata', () async {
    service.queue.add(notice(paid));
    await p.sync();
    await p.clearAll();
    expect(expenses.all, hasLength(1));
    expect(p.items, isEmpty);
    expect(p.forExpense(expenses.all.single.id), isNull);
  });
  test('retention and cap', () async {
    await p.configure(auto: false);
    for (var i = 0; i < 501; i++) {
      service.queue.add(notice(paid, key: '$i'));
    }
    await p.sync();
    expect(p.items, hasLength(500));
    clock = now.add(const Duration(days: 31));
    await p.sync();
    expect(p.items, isEmpty);
  });
  test('revocation disables native capture', () async {
    service.granted = false;
    await p.sync();
    expect(service.enabled, false);
    expect(p.enabled, false);
  });
  test('undo only deletes the linked expense', () async {
    service.queue.add(notice(paid));
    await p.sync();
    await p.review(p.items.single, reject: true);
    expect(expenses.all, isEmpty);
    expect(p.items.single.status, CaptureStatus.rejected);
  });
  test('unknown sources and ignored text never reach storage', () async {
    service.queue.addAll([
      notice(paid, package: 'org.example.other'),
      notice(ignored.first.$1),
    ]);
    await p.sync();
    expect(p.items, isEmpty);
    expect(p.ignored['otp'], 1);
    expect(
      await StorageService().loadString(walletStorageKey),
      isNot(contains(ignored.first.$1)),
    );
  });
  test('updated notification is not added twice', () async {
    service.queue.addAll([
      notice(paid),
      notice(paid, at: now.add(const Duration(seconds: 2))),
    ]);
    await p.sync();
    expect(expenses.all, hasLength(1));
    expect(p.items.first.status, CaptureStatus.duplicate);
  });
}
