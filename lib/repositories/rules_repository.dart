import 'package:sqflite/sqflite.dart';

import '../database/database_helper.dart';
import '../models/category_rule.dart';
import '../services/classifier_service.dart';

class RulesRepository {
  final DatabaseHelper _databaseHelper;

  RulesRepository({DatabaseHelper? databaseHelper})
      : _databaseHelper = databaseHelper ?? DatabaseHelper.instance;

  Future<void> add(String userId, CategoryRule rule) async {
    final keyword = rule.keyword.trim();
    final normalizedKeyword = normalize(keyword);

    if (normalizedKeyword.isEmpty) {
      throw ArgumentError('Keyword invalide.');
    }

    final db = await _databaseHelper.database;

    await db.insert(
      'category_rules',
      {
        'user_id': userId,
        'normalized_keyword': normalizedKeyword,
        'keyword': keyword,
        'category': rule.category,
      },
      conflictAlgorithm: ConflictAlgorithm.abort,
    );
  }

  Future<List<CategoryRule>> getAll(String userId) async {
    final db = await _databaseHelper.database;

    final rows = await db.query(
      'category_rules',
      where: 'user_id = ?',
      whereArgs: [userId],
      orderBy: 'keyword COLLATE NOCASE ASC',
    );

    return rows.map((row) {
      return CategoryRule(
        keyword: row['keyword'] as String,
        category: row['category'] as String,
        isUser: true,
      );
    }).toList();
  }

  Future<void> delete(
    String userId,
    CategoryRule rule,
  ) async {
    final db = await _databaseHelper.database;

    await db.delete(
      'category_rules',
      where: 'user_id = ? AND normalized_keyword = ? AND category = ?',
      whereArgs: [
        userId,
        normalize(rule.keyword),
        rule.category,
      ],
    );
  }

  Future<void> deleteAll(String userId) async {
    final db = await _databaseHelper.database;

    await db.delete(
      'category_rules',
      where: 'user_id = ?',
      whereArgs: [userId],
    );
  }
}