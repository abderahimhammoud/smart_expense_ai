import 'package:sqflite/sqflite.dart';

import '../database/database_helper.dart';
import '../models/budget.dart';

class CategoryLimitRepository {
  const CategoryLimitRepository(this.helper);
  final DatabaseHelper helper;

  Future<Map<String, Map<String, double>>> load(String user) async {
    final db = await helper.database;
    final rows = await db.query(
      'category_limits',
      where: 'user_id = ?',
      whereArgs: [user],
    );
    final limits = <String, Map<String, double>>{};
    for (final row in rows) {
      final month = row['month'] as String;
      (limits[month] ??= {})[row['category'] as String] =
          (row['cents'] as int) / 100;
    }
    return limits;
  }

  Future<void> write(
    String user,
    String month,
    String category,
    int? cents,
  ) async {
    final db = await helper.database;
    if (cents == null) {
      await db.delete(
        'category_limits',
        where: 'user_id = ? AND month = ? AND category = ?',
        whereArgs: [user, month, category],
      );
    } else {
      await db.insert('category_limits', {
        'user_id': user,
        'month': month,
        'category': category,
        'cents': cents,
      }, conflictAlgorithm: ConflictAlgorithm.replace);
    }
  }
}

class BudgetRepository {
  final DatabaseHelper _databaseHelper;

  BudgetRepository({DatabaseHelper? databaseHelper})
    : _databaseHelper = databaseHelper ?? DatabaseHelper.instance;

  Future<void> setBudget(String userId, Budget budget) async {
    if (budget.limitMad <= 0 || !budget.limitMad.isFinite) {
      throw ArgumentError('Budget invalide.');
    }

    final db = await _databaseHelper.database;

    await db.insert('budgets', {
      'user_id': userId,
      'month': budget.month,
      'limit_mad': budget.limitMad,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<List<Budget>> getAll(String userId) async {
    final db = await _databaseHelper.database;

    final rows = await db.query(
      'budgets',
      where: 'user_id = ?',
      whereArgs: [userId],
      orderBy: 'month DESC',
    );

    return rows.map((row) {
      return Budget(
        month: row['month'] as String,
        limitMad: (row['limit_mad'] as num).toDouble(),
      );
    }).toList();
  }

  Future<Budget?> getByMonth(String userId, String month) async {
    final db = await _databaseHelper.database;

    final rows = await db.query(
      'budgets',
      where: 'user_id = ? AND month = ?',
      whereArgs: [userId, month],
      limit: 1,
    );

    if (rows.isEmpty) return null;

    return Budget(
      month: rows.first['month'] as String,
      limitMad: (rows.first['limit_mad'] as num).toDouble(),
    );
  }

  Future<void> delete(String userId, String month) async {
    final db = await _databaseHelper.database;

    await db.delete(
      'budgets',
      where: 'user_id = ? AND month = ?',
      whereArgs: [userId, month],
    );
  }

  Future<void> deleteAll(String userId) async {
    final db = await _databaseHelper.database;

    await db.delete('budgets', where: 'user_id = ?', whereArgs: [userId]);
  }
}
