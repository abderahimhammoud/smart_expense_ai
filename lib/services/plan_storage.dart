import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';

import '../database/database_helper.dart';
import 'storage_service.dart';

/// Store plan data alongside the ledger for atomic export, restore and erasure.
class PlanStorage extends StorageService {
  PlanStorage(this.helper);
  final DatabaseHelper helper;

  (String, String) _split(String key) {
    final i = key.indexOf(':');
    if (i <= 0 || i == key.length - 1) throw StateError('Profil absent');
    return (key.substring(0, i), key.substring(i + 1));
  }

  @override
  Future<void> saveString(String key, String value) async {
    final (kind, owner) = _split(key);
    await (await helper.database).insert('financial_settings', {
      'user_id': owner,
      'kind': kind,
      'value': value,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  @override
  Future<String?> loadString(String key) async {
    final (kind, owner) = _split(key);
    final db = await helper.database;
    final prefs = await SharedPreferences.getInstance();
    final legacy = prefs.getString(key);
    final value = await db.transaction((tx) async {
      final rows = await tx.query(
        'financial_settings',
        where: 'user_id=? AND kind=?',
        whereArgs: [owner, kind],
      );
      if (rows.isNotEmpty) return rows.single['value'] as String;
      if (legacy != null) {
        await tx.insert('financial_settings', {
          'user_id': owner,
          'kind': kind,
          'value': legacy,
        });
      }
      return legacy;
    });
    if (legacy != null) await prefs.remove(key);
    return value;
  }
}
