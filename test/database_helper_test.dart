import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:smart_expense_ai/database/database_helper.dart';
import 'package:smart_expense_ai/repositories/budget_repository.dart';
import 'package:smart_expense_ai/providers/budget_provider.dart';
import 'package:smart_expense_ai/models/savings_goal.dart';
import 'package:smart_expense_ai/repositories/plan_repository.dart';

import 'package:smart_expense_ai/models/expense.dart';
import 'package:smart_expense_ai/repositories/expense_repository.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late DatabaseHelper helper;
  late Database db;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    helper = DatabaseHelper.forTesting(databasePath: ':memory:');
    db = await helper.database;
  });

  tearDown(() async {
    await helper.close();
  });

  group('DatabaseHelper Tests', () {
    test(
      'Upgrade from v5 keeps existing budgets and leaves renewal off',
      () async {
        final dir = await Directory.systemTemp.createTemp('budget_migration_');
        final path = '${dir.path}/plans.db';
        final upgraded = DatabaseHelper.forTesting(databasePath: path);
        addTearDown(() async {
          await upgraded.close();
          await databaseFactory.deleteDatabase(path);
          await dir.delete();
        });
        final legacy = await openDatabase(
          path,
          version: 5,
          onCreate: (db, _) async {
            await db.execute('CREATE TABLE users(id TEXT PRIMARY KEY)');
            await db.execute(
              'CREATE TABLE budgets(user_id TEXT, month TEXT, limit_mad REAL)',
            );
            await db.insert('users', {'id': 'a'});
            await db.insert('budgets', {
              'user_id': 'a',
              'month': '2026-12',
              'limit_mad': 800,
            });
          },
        );
        await legacy.close();
        final plans = PlanRepository(upgraded);
        expect(await plans.renew('a', '2027-01'), isFalse);
        expect(await plans.goals('a'), isEmpty);
        expect(
          (await BudgetRepository(databaseHelper: upgraded).getAll('a'))
              .single
              .limitMad,
          800,
        );
      },
    );
    test(
      'Renew once, keep manual overrides, isolate goals and honour opt-out',
      () async {
        for (final id in ['a', 'b']) {
          await db.insert('users', {
            'id': id,
            'username': id,
            'username_normalized': id,
            'password_hash': 'hash',
            'password_salt': 'salt',
            'created_at': '2026-01-01',
          });
        }
        var now = DateTime(2026, 12, 31);
        final p = BudgetProvider(
          repository: BudgetRepository(databaseHelper: helper),
          categoryStore: CategoryLimitRepository(helper),
          planStore: PlanRepository(helper),
          clock: () => now,
        );
        await p.loadForUser('a');
        expect(p.repeatMonthly, isFalse);
        await p.saveMonthlyPlan('2026-12', 2500, repeat: true);
        await p.setCategoryLimit('2026-12', 'Transport', 85.75);
        await p.setCategoryLimit('2026-12', 'Santé', 220);
        await p.setCategoryLimit('2027-01', 'Santé', 140);
        await p.saveGoal(
          const SavingsGoal(
            id: '1',
            name: 'Voyage',
            target: 100000,
            saved: 2475,
          ),
        );
        now = DateTime(2027, 1);
        await p.checkMonth();
        expect(p.infoFor('2027-01', 0).limit, 2500);
        expect(p.categoryLimits('2027-01'), {'Transport': 85.75, 'Santé': 140});
        await p.setCategoryLimit('2027-01', 'Santé', null);
        await p.loadForUser('b');
        expect(p.goals, isEmpty);
        expect(p.repeatMonthly, isFalse);
        expect(p.all, isEmpty);
        await p.loadForUser('a');
        expect(p.categoryLimits('2027-01').containsKey('Santé'), isFalse);
        expect(p.goals.single.saved, 2475);
        await p.deleteGoal('1');
        p.setLimit('2027-03', 900);
        now = DateTime(2027, 3, 5);
        await p.loadForUser('a');
        expect(p.goals, isEmpty);
        expect(p.infoFor('2027-02', 0).hasBudget, isFalse);
        expect(p.infoFor('2027-03', 0).limit, 900);
        await p.saveMonthlyPlan('2027-03', 900, repeat: false);
        now = DateTime(2027, 4);
        await p.loadForUser('a');
        expect(p.infoFor('2027-04', 0).hasBudget, isFalse);
        expect(p.categoryLimits('2027-04'), isEmpty);
      },
    );
    test('Category limits persist separately by account and month', () async {
      for (final id in ['a', 'b']) {
        await db.insert('users', {
          'id': id,
          'username': id,
          'username_normalized': id,
          'password_hash': 'hash',
          'password_salt': 'salt',
          'created_at': '2026-01-01',
        });
      }
      final p = BudgetProvider(
        repository: BudgetRepository(databaseHelper: helper),
        categoryStore: CategoryLimitRepository(helper),
      );
      await p.loadForUser('a');
      await p.setCategoryLimit('2026-12', 'Transport', 85.75);
      await p.setCategoryLimit('2027-01', 'Transport', 120);
      await p.loadForUser('b');
      expect(p.categoryLimits('2026-12'), isEmpty);
      await p.loadForUser('a');
      expect(p.categoryLimits('2026-12')['Transport'], 85.75);
      await p.setCategoryLimit('2026-12', 'Transport', null);
      await p.loadForUser('a');
      expect(p.categoryLimits('2026-12'), isEmpty);
      expect(p.categoryLimits('2027-01')['Transport'], 120);
      await db.delete('users', where: 'id = ?', whereArgs: ['a']);
      expect(await db.query('category_limits'), isEmpty);
    });
    test('receipt lines commit together or roll back together', () async {
      await db.insert('users', {
        'id': 'u',
        'username': 'Ahmed',
        'username_normalized': 'ahmed',
        'password_hash': 'test_hash',
        'password_salt': 'test_salt',
        'created_at': DateTime.now().toIso8601String(),
      });
      final repository = ExpenseRepository(databaseHelper: helper);
      final line = Expense(
        id: 'a',
        description: 'Lait',
        amountMad: 7,
        category: 'Alimentation',
        date: DateTime(2026),
      );
      await expectLater(
        repository.addBatch('u', [line, line]),
        throwsA(isA<DatabaseException>()),
      );
      expect(await repository.getAll('u'), isEmpty);
      await repository.addBatch('u', [line, line.copyWith(id: 'b')]);
      expect(await repository.getAll('u'), hasLength(2));
    });

    test('Database opens successfully', () {
      expect(db.isOpen, isTrue);
    });

    test('All four tables are created', () async {
      final result = await db.rawQuery(
        "SELECT name FROM sqlite_master WHERE type = 'table'",
      );

      final tableNames = result.map((row) => row['name'] as String).toList();

      expect(tableNames, contains('users'));
      expect(tableNames, contains('expenses'));
      expect(tableNames, contains('budgets'));
      expect(tableNames, contains('category_rules'));
    });

    test('Username must be unique', () async {
      await db.insert('users', {
        'id': 'user_1',
        'username': 'Ahmed',
        'username_normalized': 'ahmed',
        'password_hash': 'test_hash',
        'password_salt': 'test_salt',
        'created_at': DateTime.now().toIso8601String(),
      });

      expect(
        () => db.insert('users', {
          'id': 'user_2',
          'username': 'ahmed',
          'username_normalized': 'ahmed',
          'password_hash': 'test_hash',
          'password_salt': 'test_salt',
          'created_at': DateTime.now().toIso8601String(),
        }),
        throwsA(isA<DatabaseException>()),
      );
    });

    test('Expense IDs can be reused by different users', () async {
      for (final user in [
        ['user_1', 'Ahmed', 'ahmed'],
        ['user_2', 'Sara', 'sara'],
      ]) {
        await db.insert('users', {
          'id': user[0],
          'username': user[1],
          'username_normalized': user[2],
          'password_hash': 'test_hash',
          'password_salt': 'test_salt',
          'created_at': DateTime.now().toIso8601String(),
        });
      }

      await db.insert('expenses', {
        'user_id': 'user_1',
        'id': 'expense_1',
        'description': 'Transport',
        'amount_mad': 20.0,
        'date': '2026-12-16',
        'category': 'Transport',
      });

      await db.insert('expenses', {
        'user_id': 'user_2',
        'id': 'expense_1',
        'description': 'Food',
        'amount_mad': 50.0,
        'date': '2026-12-16',
        'category': 'Alimentation',
      });

      final result = await db.query(
        'expenses',
        where: 'user_id = ?',
        whereArgs: ['user_1'],
      );

      expect(result.length, 1);
      expect(result.first['description'], 'Transport');
    });

    test('Deleting a user deletes their expenses', () async {
      await db.insert('users', {
        'id': 'user_1',
        'username': 'Ahmed',
        'username_normalized': 'ahmed',
        'password_hash': 'test_hash',
        'password_salt': 'test_salt',
        'created_at': DateTime.now().toIso8601String(),
      });

      await db.insert('expenses', {
        'user_id': 'user_1',
        'id': 'expense_1',
        'description': 'Transport',
        'amount_mad': 20.0,
        'date': '2026-12-16',
        'category': 'Transport',
      });

      await db.delete('users', where: 'id = ?', whereArgs: ['user_1']);

      final result = await db.query(
        'expenses',
        where: 'user_id = ?',
        whereArgs: ['user_1'],
      );

      expect(result, isEmpty);
    });
  });
}
