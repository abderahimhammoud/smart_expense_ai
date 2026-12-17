import 'package:sqflite/sqflite.dart';

import '../database/database_helper.dart';
import '../models/budget.dart';

class BudgetRepository {
  final DatabaseHelper _databaseHelper;

  BudgetRepository({DatabaseHelper? databaseHelper})
      : _databaseHelper = databaseHelper ?? DatabaseHelper.instance;

  Future<void> setBudget(String userId, Budget budget) async {
    if (budget.limitMad <= 0 || !budget.limitMad.isFinite) {
      throw ArgumentError('Budget invalide.');
    }

    final db = await _databaseHelper.database;

    await db.insert(
      'budgets',
      {
        'user_id': userId,
        'month': budget.month,
        'limit_mad': budget.limitMad,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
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

  Future<Budget?> getByMonth(
    String userId,
    String month,
  ) async {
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

    await db.delete(
      'budgets',
      where: 'user_id = ?',
      whereArgs: [userId],
    );
  }
}