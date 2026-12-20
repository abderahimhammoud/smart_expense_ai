import 'package:sqflite/sqflite.dart';

import '../database/database_helper.dart';
import '../models/expense.dart';

class ExpenseRepository {
  final DatabaseHelper _databaseHelper;

  ExpenseRepository({DatabaseHelper? databaseHelper})
    : _databaseHelper = databaseHelper ?? DatabaseHelper.instance;

  Future<void> add(String userId, Expense expense) async {
    final db = await _databaseHelper.database;

    await db.insert(
      'expenses',
      _values(userId, expense),
      conflictAlgorithm: ConflictAlgorithm.abort,
    );
  }

  Future<void> addBatch(String userId, List<Expense> expenses) async {
    final db = await _databaseHelper.database;
    final batch = db.batch();
    for (final expense in expenses) {
      batch.insert(
        'expenses',
        _values(userId, expense),
        conflictAlgorithm: ConflictAlgorithm.abort,
      );
    }
    await batch.commit(noResult: true);
  }

  Map<String, Object> _values(String userId, Expense expense) => {
    'user_id': userId,
    'id': expense.id,
    'description': expense.description,
    'amount_mad': expense.amountMad,
    'date': expense.date.toIso8601String(),
    'category': expense.category,
  };

  Future<List<Expense>> getAll(String userId) async {
    final db = await _databaseHelper.database;

    final rows = await db.query(
      'expenses',
      where: 'user_id = ?',
      whereArgs: [userId],
      orderBy: 'date DESC',
    );

    return rows.map((row) {
      return Expense(
        id: row['id'] as String,
        description: row['description'] as String,
        amountMad: (row['amount_mad'] as num).toDouble(),
        date: DateTime.parse(row['date'] as String),
        category: row['category'] as String,
      );
    }).toList();
  }

  Future<void> update(String userId, Expense expense) async {
    final db = await _databaseHelper.database;

    final updated = await db.update(
      'expenses',
      {
        'description': expense.description,
        'amount_mad': expense.amountMad,
        'date': expense.date.toIso8601String(),
        'category': expense.category,
      },
      where: 'user_id = ? AND id = ?',
      whereArgs: [userId, expense.id],
    );
    if (updated == 0) throw StateError('Dépense introuvable');
  }

  Future<void> delete(String userId, String expenseId) async {
    final db = await _databaseHelper.database;

    await db.delete(
      'expenses',
      where: 'user_id = ? AND id = ?',
      whereArgs: [userId, expenseId],
    );
  }

  Future<void> deleteAll(String userId) async {
    final db = await _databaseHelper.database;

    await db.delete('expenses', where: 'user_id = ?', whereArgs: [userId]);
  }
}
