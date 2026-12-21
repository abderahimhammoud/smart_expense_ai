import 'package:sqflite/sqflite.dart';

import 'expense_repository.dart';
import '../database/database_helper.dart';

typedef Row = Map<String, Object?>;

const keys = {
  'expenses': ['id'],
  'budgets': ['month'],
  'category_rules': ['normalized_keyword', 'category'],
};

// Triggers also cover bulk replacement, budget changes and personal rules.
// Only cloud profiles produce queue entries.
Future<void> installSync(Database db) async {
  await db.execute('''CREATE TABLE sync_state(
    user_id TEXT REFERENCES users(id) ON DELETE CASCADE,
    kind TEXT,a TEXT,b TEXT,time INTEGER,deleted INTEGER,dirty INTEGER,
    PRIMARY KEY(user_id,kind,a,b))''');
  for (final entry in keys.entries) {
    for (final event in ['INSERT', 'UPDATE', 'DELETE']) {
      final deleted = event == 'DELETE';
      final row = deleted ? 'OLD' : 'NEW';
      final a = '$row.${entry.value.first}';
      final b = entry.value.length == 1 ? "''" : '$row.category';
      final table = entry.key;
      // Advance the per-record clock even for writes in the same millisecond.
      await db.execute(
        """CREATE TRIGGER track_${table}_$event AFTER $event ON $table
        WHEN $row.user_id LIKE 'cloud:%'
        BEGIN
          UPDATE sync_state SET time=max(time+1,CAST((julianday('now')-2440587.5)*86400000 AS INTEGER)),
            deleted=${deleted ? 1 : 0},dirty=1
            WHERE user_id=$row.user_id AND kind='$table' AND a=$a AND b=$b;
          INSERT INTO sync_state SELECT $row.user_id,'$table',$a,$b,
            CAST((julianday('now')-2440587.5)*86400000 AS INTEGER),${deleted ? 1 : 0},1
            WHERE NOT EXISTS (SELECT 1 FROM sync_state WHERE user_id=$row.user_id
              AND kind='$table' AND a=$a AND b=$b);
        END""",
      );
    }
  }
}

class CloudExpenseRepository extends ExpenseRepository {
  CloudExpenseRepository(this.store) : super(databaseHelper: store);
  final DatabaseHelper store;

  Future<bool> hasData(String user) async {
    final db = await store.database;
    for (final table in keys.keys) {
      if ((await db.query(
        table,
        where: 'user_id=?',
        whereArgs: [user],
        limit: 1,
      )).isNotEmpty) {
        return true;
      }
    }
    return false;
  }

  Future<void> prepare(String user, String email, String? source) async {
    final db = await store.database;
    await db.transaction((tx) async {
      if ((await tx.query(
        'users',
        where: 'id=?',
        whereArgs: [user],
      )).isNotEmpty) {
        await tx.update(
          'users',
          {'email': email},
          where: 'id=?',
          whereArgs: [user],
        );
        return;
      }
      await tx.insert('users', {
        'email': email,
        'id': user,
        'username': user,
        'username_normalized': user,
        'name': email,
        'password_hash': '',
        'password_salt': '',
        'created_at': DateTime.now().toIso8601String(),
      });
      if (source == null) return;
      for (final table in keys.keys) {
        for (final row in await tx.query(
          table,
          where: 'user_id=?',
          whereArgs: [source],
        )) {
          await tx.insert(table, {...row, 'user_id': user});
        }
      }
    });
  }

  Future<void> discard(String user) async {
    if (!user.startsWith('cloud:')) throw ArgumentError();
    await (await store.database).transaction((tx) async {
      // DELETE triggers write sync_state rows that require a live user.
      // Remove tracked data first, then cascade away the entire sync queue.
      for (final table in keys.keys) {
        await tx.delete(table, where: 'user_id=?', whereArgs: [user]);
      }
      await tx.delete('users', where: 'id=?', whereArgs: [user]);
    });
  }

  Future<List<Row>> pending(String user) async {
    final db = await store.database;
    return db.transaction((tx) async {
      final changes = <Row>[];
      for (final state in await tx.query(
        'sync_state',
        where: 'user_id=? AND dirty=1',
        whereArgs: [user],
        limit: 250,
      )) {
        final table = state['kind'] as String;
        final id = _identity(user, state);
        final deleted = state['deleted'] == 1;
        Row? data;
        if (!deleted) {
          final rows = await tx.query(
            table,
            where: _where(id),
            whereArgs: id.values.toList(),
          );
          data = Map.of(rows.single)..removeWhere((k, _) => id.containsKey(k));
        }
        changes.add(
          {...state, 'data': data, 'deleted': deleted}
            ..remove('dirty')
            ..remove('user_id'),
        );
      }
      return changes;
    });
  }

  Row _identity(String user, Row record) {
    final fields = keys[record['kind']]!;
    return {
      'user_id': user,
      fields.first: record['a'],
      if (fields.length > 1) fields.last: record['b'],
    };
  }

  String _where(Row id) => id.keys.map((k) => '$k=?').join(' AND ');

  Future<bool> merge(String user, List<Row> sent, List<Row> records) async {
    final db = await store.database;
    final versions = {
      for (final r in sent) (r['kind'], r['a'], r['b']): r['time'],
    };
    return db.transaction((tx) async {
      var changed = false;
      for (final r in records) {
        final table = r['kind'] as String;
        final key = {'user_id': user, 'kind': table, 'a': r['a'], 'b': r['b']};
        final old = (await tx.query(
          'sync_state',
          where: _where(key),
          whereArgs: key.values.toList(),
        )).firstOrNull;
        if (old != null) {
          if (old['dirty'] == 1 &&
              versions[(table, r['a'], r['b'])] != old['time']) {
            continue;
          }
          if (old['dirty'] == 0 && (old['time'] as int) >= (r['time'] as int)) {
            continue;
          }
        }
        final id = _identity(user, r);
        if (r['deleted'] == true) {
          await tx.delete(
            table,
            where: _where(id),
            whereArgs: id.values.toList(),
          );
        } else {
          final data = r['data'] as Row;
          await tx.insert(table, {
            ...data,
            ...id,
          }, conflictAlgorithm: ConflictAlgorithm.replace);
        }
        // Replace the trigger entry in the same transaction, preventing echoes.
        await tx.insert('sync_state', {
          ...key,
          'time': r['time'],
          'deleted': r['deleted'] == true ? 1 : 0,
          'dirty': 0,
        }, conflictAlgorithm: ConflictAlgorithm.replace);
        changed = true;
      }
      return changed;
    });
  }
}
