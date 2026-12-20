import 'package:sqflite/sqflite.dart';

import '../database/database_helper.dart';
import '../models/savings_goal.dart';

class PlanRepository {
  const PlanRepository(this.helper);
  final DatabaseHelper helper;

  Future<List<SavingsGoal>> goals(String user) async {
    final db = await helper.database;
    final rows = await db.query(
      'savings_goals',
      where: 'user_id=?',
      whereArgs: [user],
      orderBy: 'id',
    );
    return [
      for (final r in rows)
        SavingsGoal(
          id: r['id'] as String,
          name: r['name'] as String,
          target: r['target'] as int,
          saved: r['saved'] as int,
        ),
    ];
  }

  Future<void> writeGoal(String user, SavingsGoal goal) async {
    final db = await helper.database;
    await db.insert('savings_goals', {
      'user_id': user,
      'id': goal.id,
      'name': goal.name,
      'target': goal.target,
      'saved': goal.saved,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> removeGoal(String user, String id) async {
    final db = await helper.database;
    await db.delete(
      'savings_goals',
      where: 'user_id=? AND id=?',
      whereArgs: [user, id],
    );
  }

  Future<void> saveMonth(
    String user,
    String month,
    double? amount,
    bool repeat,
  ) async {
    final db = await helper.database;
    await db.transaction((tx) async {
      if (amount == null) {
        await tx.delete(
          'budgets',
          where: 'user_id=? AND month=?',
          whereArgs: [user, month],
        );
      } else {
        await tx.insert('budgets', {
          'user_id': user,
          'month': month,
          'limit_mad': amount,
        }, conflictAlgorithm: ConflictAlgorithm.replace);
      }
      if (repeat && amount != null) {
        await tx.insert('budget_renewal', {
          'user_id': user,
          'last_month': month,
        }, conflictAlgorithm: ConflictAlgorithm.replace);
      } else {
        await tx.delete(
          'budget_renewal',
          where: 'user_id=?',
          whereArgs: [user],
        );
      }
    });
  }

  // Advance once per active month. Never backfill months the user skipped.
  Future<bool> renew(String user, String month) async {
    final db = await helper.database;
    return db.transaction((tx) async {
      final rows = await tx.query(
        'budget_renewal',
        where: 'user_id=?',
        whereArgs: [user],
      );
      if (rows.isEmpty) return false;
      final last = rows.single['last_month'] as String;
      if (last.compareTo(month) >= 0) return true;
      final sources = await tx.query(
        'budgets',
        columns: ['month'],
        where: 'user_id=? AND month>=? AND month<?',
        whereArgs: [user, last, month],
        orderBy: 'month DESC',
        limit: 1,
      );
      if (sources.isNotEmpty) {
        final source = sources.single['month'] as String;
        await tx.rawInsert(
          '''
          INSERT OR IGNORE INTO budgets(user_id,month,limit_mad)
          SELECT user_id,?,limit_mad FROM budgets WHERE user_id=? AND month=?
          AND NOT EXISTS (SELECT 1 FROM sync_state WHERE user_id=? AND kind='budgets' AND a=? AND deleted=1)
        ''',
          [month, user, source, user, month],
        );
        await tx.rawInsert(
          '''
          INSERT OR IGNORE INTO category_limits(user_id,month,category,cents)
          SELECT user_id,?,category,cents FROM category_limits WHERE user_id=? AND month=?
        ''',
          [month, user, source],
        );
      }
      await tx.update(
        'budget_renewal',
        {'last_month': month},
        where: 'user_id=?',
        whereArgs: [user],
      );
      return true;
    });
  }
}
