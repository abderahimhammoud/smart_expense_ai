import 'dart:convert';

import 'package:cryptography/cryptography.dart';
import 'package:sqflite/sqflite.dart';

import '../coach/models.dart';
import '../providers/recurring_provider.dart';

typedef _Row = Map<String, Object?>;

class LedgerBackup {
  LedgerBackup._(this._tables);
  final Map<String, List<_Row>> _tables;
  static const maxBytes = 8 * 1024 * 1024;
  static const _columns = {
    'expenses': ['id', 'description', 'amount_mad', 'date', 'category'],
    'budgets': ['month', 'limit_mad'],
    'category_rules': ['normalized_keyword', 'keyword', 'category'],
    'category_limits': ['month', 'category', 'cents'],
    'savings_goals': ['id', 'name', 'target', 'saved'],
    'budget_renewal': ['last_month'],
    'financial_settings': ['kind', 'value'],
  };

  int count(String table) => _tables[table]!.length;

  static Future<LedgerBackup> capture(Database db, String owner) =>
      db.transaction((tx) async {
        final tables = <String, List<_Row>>{};
        for (final entry in _columns.entries) {
          tables[entry.key] = await tx.query(
            entry.key,
            columns: entry.value,
            where: 'user_id=?',
            whereArgs: [owner],
          );
        }
        return _validate(tables);
      });

  static Future<String> _digest(String data) async =>
      base64Encode((await Sha256().hash(utf8.encode(data))).bytes);

  Future<String> encode() async {
    final payload = jsonEncode(_tables);
    final file = jsonEncode({
      'format': 'FinFloussi/1',
      'payload': payload,
      'sha256': await _digest(payload),
    });
    _check(utf8.encode(file).length <= maxBytes);
    return file;
  }

  static Future<LedgerBackup> decode(String file) async {
    _check(utf8.encode(file).length <= maxBytes);
    final envelope = jsonDecode(file) as Map;
    final payload = envelope['payload'] as String;
    _check(
      envelope['format'] == 'FinFloussi/1' &&
          envelope['sha256'] == await _digest(payload),
    );
    return _validate(jsonDecode(payload) as Map);
  }

  static void _check(bool valid) {
    if (!valid) throw const FormatException('Archive FinFloussi invalide');
  }

  static void _money(num value) =>
      _check(value.isFinite && value > 0 && value <= 9000000000000);
  static void _month(String value) =>
      _check(RegExp(r'^[0-9]{4}-(0[1-9]|1[0-2])$').hasMatch(value));
  static void _date(String value) {
    final d = DateTime.parse(value);
    _check(
      d.year >= 1900 &&
          d.year <= 9999 &&
          value.startsWith(d.toIso8601String().substring(0, 10)),
    );
  }

  static String _settings(String kind, String value) {
    final data = jsonDecode(value) as Map;
    final ids = <String>{};
    if (kind == 'monthly_bills_v1') {
      final plans = [
        for (final item in data['plans'] as List) MonthlyBill.fromJson(item),
      ];
      for (final p in plans) {
        _check(
          ids.add(p.id) &&
              p.id.isNotEmpty &&
              p.name.trim().isNotEmpty &&
              p.first.year >= 1900 &&
              p.first.year <= 9998,
        );
        _money(p.amount);
        p.skipped.forEach(_month);
      }
      final links = Map<String, String>.from(data['links'] ?? {});
      _check(links.values.toSet().length == links.length);
      return jsonEncode({'plans': plans, 'links': links, 'alerts': false});
    }
    _check(kind == 'coach_v1');
    final costs = [
      for (final item in data['costs'] as List) FixedCost.fromJson(item),
    ];
    for (final c in costs) {
      _check(ids.add(c.id) && c.name.trim().isNotEmpty);
      _money(c.amountMad);
    }
    final paid = Map<String, String>.from(data['paid'] ?? {});
    paid.values.forEach(_month);
    return jsonEncode({'costs': costs, 'paid': paid});
  }

  static LedgerBackup _validate(Map raw) {
    final tables = <String, List<_Row>>{};
    _check(raw.length == _columns.length);
    for (final entry in _columns.entries) {
      final rows = tables[entry.key] = <_Row>[];
      for (final item in raw[entry.key] as List) {
        final row = Map<String, Object?>.from(item as Map);
        _check(row.length == entry.value.length);
        for (final field in entry.value) {
          final v = row[field];
          switch (field) {
            case 'amount_mad':
            case 'limit_mad':
              _money(v as num);
            case 'saved':
            case 'target':
            case 'cents':
              _check(
                v is int &&
                    v >= (field == 'saved' ? 0 : 1) &&
                    v <= 900000000000000,
              );
            case 'month':
            case 'last_month':
              _month(v as String);
            case 'date':
              _date(v as String);
            case 'value':
              row[field] = _settings(row['kind'] as String, v as String);
            default:
              _check(
                v is String && (field == 'description' || v.trim().isNotEmpty),
              );
          }
        }
        rows.add(row);
      }
    }
    return LedgerBackup._(tables);
  }

  Future<void> restore(Database db, String? Function() active) =>
      db.transaction((tx) async {
        if (active() != 'local') throw StateError('Profil invité requis');
        final batch = tx.batch();
        for (final table in _tables.entries) {
          if ((await tx.query(
            table.key,
            columns: ['user_id'],
            where: 'user_id=?',
            whereArgs: ['local'],
            limit: 1,
          )).isNotEmpty) {
            throw const OccupiedProfile();
          }
          for (final row in table.value) {
            batch.insert(table.key, {'user_id': 'local', ...row});
          }
        }
        await batch.commit(noResult: true);
        if (active() != 'local') throw StateError('Profil modifié');
      });
}

class OccupiedProfile implements Exception {
  const OccupiedProfile();
}
