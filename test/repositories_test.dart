
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:smart_expense_ai/database/database_helper.dart';
import 'package:smart_expense_ai/models/budget.dart';
import 'package:smart_expense_ai/models/category_rule.dart';
import 'package:smart_expense_ai/models/expense.dart';
import 'package:smart_expense_ai/repositories/user_repository.dart';
import 'package:smart_expense_ai/repositories/expense_repository.dart';
import 'package:smart_expense_ai/repositories/budget_repository.dart';
import 'package:smart_expense_ai/repositories/rules_repository.dart';

void main() {
  late DatabaseHelper databaseHelper;
  late UserRepository userRepository;
  late ExpenseRepository expenseRepository;
  late BudgetRepository budgetRepository;
  late RulesRepository rulesRepository;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    databaseHelper = DatabaseHelper.forTesting(
      databasePath: ':memory:',
    );

    userRepository = UserRepository(
      databaseHelper: databaseHelper,
    );

    expenseRepository = ExpenseRepository(
      databaseHelper: databaseHelper,
    );

    budgetRepository = BudgetRepository(
      databaseHelper: databaseHelper,
    );

    rulesRepository = RulesRepository(
      databaseHelper: databaseHelper,
    );

    // Ouvrir la base et créer les tables.
    await databaseHelper.database;
  });

  tearDown(() async {
    await databaseHelper.close();
  });

  Future<void> createTestUser(String id, String username) async {
    await userRepository.createUser(
      id: id,
      username: username,
      passwordHash: 'test_hash',
      passwordSalt: 'test_salt',
      createdAt: DateTime(2026, 12, 17).toIso8601String(),
    );
  }

  group('UserRepository', () {
    test('creates and finds a user', () async {
      await createTestUser('user_1', 'Ahmed');

      final user = await userRepository.findByUsername('Ahmed');

      expect(user, isNotNull);
      expect(user!['id'], 'user_1');
      expect(user['username'], 'Ahmed');
    });

    test('username lookup ignores letter case and spaces', () async {
      await createTestUser('user_1', 'Ahmed');

      final user = await userRepository.findByUsername('  AHMED  ');

      expect(user, isNotNull);
      expect(user!['id'], 'user_1');
    });

    test('does not allow duplicate normalized usernames', () async {
      await createTestUser('user_1', 'Ahmed');

      expect(
        () => createTestUser('user_2', 'AHMED'),
        throwsA(anything),
      );
    });
  });

  group('ExpenseRepository', () {
    test('stores and retrieves expenses for one user only', () async {
      await createTestUser('user_1', 'Ahmed');
      await createTestUser('user_2', 'Sara');

      final expense = Expense(
        id: 'expense_1',
        description: 'Transport',
        amountMad: 30,
        date: DateTime(2026, 12, 17),
        category: 'Transport',
      );

      await expenseRepository.add('user_1', expense);
      await expenseRepository.add('user_2', expense);

      final user1Expenses = await expenseRepository.getAll('user_1');
      final user2Expenses = await expenseRepository.getAll('user_2');

      expect(user1Expenses.length, 1);
      expect(user2Expenses.length, 1);

      expect(user1Expenses.first.description, 'Transport');
      expect(user2Expenses.first.amountMad, 30);
    });

    test('updates and deletes only the selected user expense', () async {
      await createTestUser('user_1', 'Ahmed');
      await createTestUser('user_2', 'Sara');

      final expense = Expense(
        id: 'expense_1',
        description: 'Transport',
        amountMad: 30,
        date: DateTime(2026, 12, 17),
        category: 'Transport',
      );

      await expenseRepository.add('user_1', expense);
      await expenseRepository.add('user_2', expense);

      final updatedExpense = Expense(
        id: 'expense_1',
        description: 'Updated transport',
        amountMad: 50,
        date: DateTime(2026, 12, 17),
        category: 'Transport',
      );

      await expenseRepository.update('user_1', updatedExpense);

      final user1Expenses = await expenseRepository.getAll('user_1');
      final user2Expenses = await expenseRepository.getAll('user_2');

      expect(user1Expenses.first.amountMad, 50);
      expect(user2Expenses.first.amountMad, 30);

      await expenseRepository.delete('user_1', 'expense_1');

      expect(await expenseRepository.getAll('user_1'), isEmpty);
      expect(await expenseRepository.getAll('user_2'), hasLength(1));
    });
  });

  group('BudgetRepository', () {
    test('stores budgets separately for each user', () async {
      await createTestUser('user_1', 'Ahmed');
      await createTestUser('user_2', 'Sara');

      await budgetRepository.setBudget(
        'user_1',
        const Budget(month: '2026-12', limitMad: 1500),
      );

      await budgetRepository.setBudget(
        'user_2',
        const Budget(month: '2026-12', limitMad: 2500),
      );

      final user1Budget = await budgetRepository.getByMonth(
        'user_1',
        '2026-12',
      );

      final user2Budget = await budgetRepository.getByMonth(
        'user_2',
        '2026-12',
      );

      expect(user1Budget!.limitMad, 1500);
      expect(user2Budget!.limitMad, 2500);
    });

    test('updates an existing monthly budget', () async {
      await createTestUser('user_1', 'Ahmed');

      await budgetRepository.setBudget(
        'user_1',
        const Budget(month: '2026-12', limitMad: 1500),
      );

      await budgetRepository.setBudget(
        'user_1',
        const Budget(month: '2026-12', limitMad: 2000),
      );

      final budgets = await budgetRepository.getAll('user_1');

      expect(budgets, hasLength(1));
      expect(budgets.first.limitMad, 2000);
    });
  });

  group('RulesRepository', () {
    test('stores rules separately for each user', () async {
      await createTestUser('user_1', 'Ahmed');
      await createTestUser('user_2', 'Sara');

      await rulesRepository.add(
        'user_1',
        const CategoryRule(
          keyword: 'Taxi',
          category: 'Transport',
          isUser: true,
        ),
      );

      await rulesRepository.add(
        'user_2',
        const CategoryRule(
          keyword: 'Restaurant',
          category: 'Food',
          isUser: true,
        ),
      );

      final user1Rules = await rulesRepository.getAll('user_1');
      final user2Rules = await rulesRepository.getAll('user_2');

      expect(user1Rules, hasLength(1));
      expect(user2Rules, hasLength(1));

      expect(user1Rules.first.keyword, 'Taxi');
      expect(user2Rules.first.keyword, 'Restaurant');
    });

    test('deletes only the selected user rule', () async {
      await createTestUser('user_1', 'Ahmed');
      await createTestUser('user_2', 'Sara');

      const rule = CategoryRule(
        keyword: 'Taxi',
        category: 'Transport',
        isUser: true,
      );

      await rulesRepository.add('user_1', rule);
      await rulesRepository.add('user_2', rule);

      await rulesRepository.delete('user_1', rule);

      expect(await rulesRepository.getAll('user_1'), isEmpty);
      expect(await rulesRepository.getAll('user_2'), hasLength(1));
    });
  });

  group('Database relationships', () {
    test('deleting a user deletes their related data', () async {
      await createTestUser('user_1', 'Ahmed');
      await createTestUser('user_2', 'Sara');

      await expenseRepository.add(
        'user_1',
        Expense(
          id: 'expense_1',
          description: 'Food',
          amountMad: 40,
          date: DateTime(2026, 12, 17),
          category: 'Food',
        ),
      );

      await budgetRepository.setBudget(
        'user_1',
        const Budget(month: '2026-12', limitMad: 1500),
      );

      await rulesRepository.add(
        'user_1',
        const CategoryRule(
          keyword: 'Taxi',
          category: 'Transport',
          isUser: true,
        ),
      );

      final db = await databaseHelper.database;

      await db.delete(
        'users',
        where: 'id = ?',
        whereArgs: ['user_1'],
      );

      expect(await userRepository.findById('user_1'), isNull);
      expect(await expenseRepository.getAll('user_1'), isEmpty);
      expect(await budgetRepository.getAll('user_1'), isEmpty);
      expect(await rulesRepository.getAll('user_1'), isEmpty);

      // L'autre utilisateur reste intact.
      expect(await userRepository.findById('user_2'), isNotNull);
    });
  });
}
