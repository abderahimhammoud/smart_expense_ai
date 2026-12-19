import 'dart:typed_data';

import 'package:sqflite/sqflite.dart';

import '../database/database_helper.dart';

class UserRepository {
  final DatabaseHelper _databaseHelper;

  UserRepository({DatabaseHelper? databaseHelper})
    : _databaseHelper = databaseHelper ?? DatabaseHelper.instance;

  String _normalizeUsername(String username) {
    return username.trim().toLowerCase();
  }

  String _normalizeEmail(String email) {
    return email.trim().toLowerCase();
  }

  Future<void> saveProfile(
    String id,
    String first,
    String last,
    int age,
    Uint8List? avatar,
  ) async {
    final db = await _databaseHelper.database;
    final count = await db.update(
      'users',
      {
        'name': '$first $last',
        'first_name': first,
        'last_name': last,
        'age': age,
        'avatar': avatar,
      },
      where: 'id = ?',
      whereArgs: [id],
    );
    if (count != 1) throw StateError('Profil introuvable');
  }

  Future<void> createUser({
    required String id,
    required String username,
    required String passwordHash,
    required String passwordSalt,
    required String createdAt,
    String name = '',
    String? email,
  }) async {
    final db = await _databaseHelper.database;

    final normalizedEmail = email == null || email.trim().isEmpty
        ? null
        : _normalizeEmail(email);

    await db.insert('users', {
      'id': id,
      'username': username.trim(),
      'username_normalized': _normalizeUsername(username),
      'name': name.trim(),
      'email': email?.trim(),
      'email_normalized': normalizedEmail,
      'password_hash': passwordHash,
      'password_salt': passwordSalt,
      'created_at': createdAt,
    }, conflictAlgorithm: ConflictAlgorithm.abort);
  }

  Future<Map<String, Object?>?> findByUsername(String username) async {
    final db = await _databaseHelper.database;

    final results = await db.query(
      'users',
      where: 'username_normalized = ?',
      whereArgs: [_normalizeUsername(username)],
      limit: 1,
    );

    if (results.isEmpty) return null;

    return results.first;
  }

  Future<Map<String, Object?>?> findByEmail(String email) async {
    final db = await _databaseHelper.database;

    final results = await db.query(
      'users',
      where: 'email_normalized = ?',
      whereArgs: [_normalizeEmail(email)],
      limit: 1,
    );

    if (results.isEmpty) return null;

    return results.first;
  }

  Future<Map<String, Object?>?> findById(String userId) async {
    final db = await _databaseHelper.database;

    final results = await db.query(
      'users',
      where: 'id = ?',
      whereArgs: [userId],
      limit: 1,
    );

    if (results.isEmpty) return null;

    return results.first;
  }

  Future<bool> usernameExists(String username) async {
    final user = await findByUsername(username);
    return user != null;
  }

  Future<bool> emailExists(String email) async {
    final user = await findByEmail(email);
    return user != null;
  }
}
