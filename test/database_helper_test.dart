import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:smart_expense_ai/database/database_helper.dart';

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
