import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smart_expense_ai/database/database_helper.dart';
import 'package:smart_expense_ai/services/ledger_backup.dart';
import 'package:smart_expense_ai/services/plan_storage.dart';
import 'package:smart_expense_ai/services/budget_calc.dart';
import 'package:smart_expense_ai/coach/settings.dart';
import 'package:smart_expense_ai/coach/models.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late DatabaseHelper helper;
  late Database db;
  late PlanStorage plans;
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });
  setUp(() async {
    SharedPreferences.setMockInitialValues({
      'monthly_bills_v1:cloud:a': jsonEncode({
        'plans': [
          {
            'id': 'rent',
            'name': 'Rent',
            'amount': 200,
            'category': 'Other',
            'first': '2026-12-01',
          },
        ],
        'alerts': true,
      }),
    });
    helper = DatabaseHelper.forTesting(databasePath: ':memory:');
    db = await helper.database;
    for (final id in ['local', 'cloud:a']) {
      await db.insert('users', {
        'id': id,
        'username': id,
        'username_normalized': id,
        'password_hash': 'private',
        'password_salt': 'private',
        'created_at': '2026-12-01',
      });
    }
    plans = PlanStorage(helper);
    await plans.loadString('monthly_bills_v1:cloud:a');
    await db.insert('expenses', {
      'user_id': 'cloud:a',
      'id': 'one',
      'description': 'Coffee',
      'amount_mad': 10.5,
      'category': 'Food',
      'date': '2026-12-01',
    });
    await db.insert('budgets', {
      'user_id': 'cloud:a',
      'month': '2026-12',
      'limit_mad': 1000,
    });
  });
  tearDown(() => helper.close());
  test('Centime arithmetic agrees with alerts', () {
    final b = BudgetCalc.calculate(limit: 0.3, spent: 0.1 + 0.2);
    expect(b.remaining, 0);
    expect(b.isExceeded, false);
    expect(b.alert, BudgetAlert.reached);
  });
  test(
    'Coach follows the profile and archives omit account metadata',
    () async {
      final settings = CoachSettingsProvider(plans);
      await settings.switchProfile('cloud:a');
      final pending = settings.put(const FixedCost('x', 'Internet', 99));
      await settings.switchProfile('local');
      await pending;
      expect(settings.costs, isEmpty);
      final file = await (await LedgerBackup.capture(db, 'cloud:a')).encode();
      expect(file, isNot(contains('private')));
      expect(file, isNot(contains('cloud:a')));
      final copy = await LedgerBackup.decode(file);
      expect(copy.count('expenses'), 1);
      await copy.restore(db, () => 'local');
      await settings.load();
      expect(settings.costs.single.amountMad, 99);
      final data = jsonDecode(
        (await plans.loadString('monthly_bills_v1:local'))!,
      );
      expect(data['alerts'], false);
      expect(data['plans'].single['name'], 'Rent');
      expect((await LedgerBackup.capture(db, 'local')).count('budgets'), 1);
      await expectLater(
        copy.restore(db, () => 'local'),
        throwsA(isA<OccupiedProfile>()),
      );
      await expectLater(
        LedgerBackup.decode(file.replaceFirst('Coffee', 'Tea')),
        throwsFormatException,
      );
    },
  );
  test('A profile switch rolls back the entire restore', () async {
    final copy = await LedgerBackup.capture(db, 'cloud:a');
    var first = true;
    await expectLater(
      copy.restore(db, () {
        if (first) {
          first = false;
          return 'local';
        }
        return 'cloud:a';
      }),
      throwsStateError,
    );
    expect((await LedgerBackup.capture(db, 'local')).count('expenses'), 0);
  });
}
