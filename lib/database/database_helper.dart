import '../repositories/cloud_expense_repository.dart';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi_web/sqflite_ffi_web.dart';

class DatabaseHelper {
  DatabaseHelper._({String? databasePath}) : _customDatabasePath = databasePath;

  static final DatabaseHelper instance = DatabaseHelper._();

  factory DatabaseHelper.forTesting({required String databasePath}) {
    return DatabaseHelper._(databasePath: databasePath);
  }

  final String? _customDatabasePath;

  Database? _database;

  static const int _databaseVersion = 7;
  static const String _databaseName = 'smart_expense_ai.db';

  Future<Database> get database async {
    if (_database != null && _database!.isOpen) {
      return _database!;
    }

    _database = await _initDatabase();
    return _database!;
  }

  Future<Database> _initDatabase() async {
    if (kIsWeb) {
      databaseFactory = databaseFactoryFfiWeb;
    }

    final databasePath =
        _customDatabasePath ??
        (kIsWeb
            ? _databaseName
            : join(await getDatabasesPath(), _databaseName));

    return await openDatabase(
      databasePath,
      version: _databaseVersion,
      onConfigure: (db) async {
        await db.execute('PRAGMA foreign_keys = ON');
      },
      onCreate: _createDatabase,
      onUpgrade: _onUpgrade,
    );
  }

  Future<void> close() async {
    if (_database != null && _database!.isOpen) {
      await _database!.close();
    }

    _database = null;
  }

  Future<void> _createDatabase(Database db, int version) async {
    await db.execute('''
      CREATE TABLE users (
        id TEXT PRIMARY KEY,
        username TEXT NOT NULL,
        username_normalized TEXT NOT NULL UNIQUE,
        name TEXT NOT NULL DEFAULT '',
        first_name TEXT,
        last_name TEXT,
        age INTEGER,
        avatar BLOB,
        email TEXT,
        email_normalized TEXT,
        password_hash TEXT NOT NULL,
        password_salt TEXT NOT NULL,
        created_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE UNIQUE INDEX idx_users_email_normalized
      ON users(email_normalized)
      WHERE email_normalized IS NOT NULL
    ''');

    await db.execute('''
      CREATE TABLE expenses (
        user_id TEXT NOT NULL,
        id TEXT NOT NULL,
        description TEXT NOT NULL,
        amount_mad REAL NOT NULL,
        date TEXT NOT NULL,
        category TEXT NOT NULL,
        PRIMARY KEY (user_id, id),
        FOREIGN KEY (user_id)
          REFERENCES users(id)
          ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE TABLE budgets (
        user_id TEXT NOT NULL,
        month TEXT NOT NULL,
        limit_mad REAL NOT NULL,
        PRIMARY KEY (user_id, month),
        FOREIGN KEY (user_id)
          REFERENCES users(id)
          ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE TABLE category_rules (
        user_id TEXT NOT NULL,
        normalized_keyword TEXT NOT NULL,
        keyword TEXT NOT NULL,
        category TEXT NOT NULL,
        PRIMARY KEY (user_id, normalized_keyword, category),
        FOREIGN KEY (user_id)
          REFERENCES users(id)
          ON DELETE CASCADE
      )
    ''');

    await _createCategoryLimits(db);
    await _createPlans(db);
    await _createFinancialSettings(db);
    await installSync(db);
    await db.execute('''
      CREATE INDEX idx_expenses_user_date
      ON expenses(user_id, date)
    ''');
  }

  Future<void> _createCategoryLimits(Database db) => db.execute('''
    CREATE TABLE category_limits (
      user_id TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
      month TEXT NOT NULL,
      category TEXT NOT NULL,
      cents INTEGER NOT NULL CHECK (cents > 0),
      PRIMARY KEY (user_id, month, category)
    )
  ''');

  Future<void> _createPlans(Database db) async {
    await db.execute('''
      CREATE TABLE savings_goals (
        user_id TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
        id TEXT NOT NULL, name TEXT NOT NULL,
        target INTEGER NOT NULL CHECK(target > 0),
        saved INTEGER NOT NULL CHECK(saved >= 0),
        PRIMARY KEY(user_id, id)
      )
    ''');
    await db.execute('''
      CREATE TABLE budget_renewal (
        user_id TEXT PRIMARY KEY REFERENCES users(id) ON DELETE CASCADE,
        last_month TEXT NOT NULL
      )
    ''');
  }

  Future<void> _createFinancialSettings(Database db) => db.execute('''
    CREATE TABLE financial_settings (
      user_id TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
      kind TEXT NOT NULL,
      value TEXT NOT NULL,
      PRIMARY KEY (user_id, kind)
    )
  ''');

  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 7) await _createFinancialSettings(db);
    if (oldVersion < 6) await _createPlans(db);
    if (oldVersion < 5) await _createCategoryLimits(db);
    if (oldVersion < 4) {
      if (oldVersion >= 2) {
        await db.execute(
          "UPDATE users SET email=name WHERE id LIKE 'cloud:%' AND email IS NULL AND name LIKE '%@%'",
        );
      }
      for (final column in [
        'first_name TEXT',
        'last_name TEXT',
        'age INTEGER',
        'avatar BLOB',
      ]) {
        await db.execute('ALTER TABLE users ADD COLUMN $column');
      }
    }
    if (oldVersion < 3) await installSync(db);
    if (oldVersion < 2) {
      await db.execute('''
        ALTER TABLE users
        ADD COLUMN name TEXT NOT NULL DEFAULT ''
      ''');

      await db.execute('''
        ALTER TABLE users
        ADD COLUMN email TEXT
      ''');

      await db.execute('''
        ALTER TABLE users
        ADD COLUMN email_normalized TEXT
      ''');

      await db.execute('''
        CREATE UNIQUE INDEX idx_users_email_normalized
        ON users(email_normalized)
        WHERE email_normalized IS NOT NULL
      ''');
    }
  }
}
