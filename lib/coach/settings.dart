import 'dart:convert';

import 'package:smart_expense_ai/utils/formatters.dart';
import 'package:flutter/foundation.dart';
import 'package:smart_expense_ai/services/storage_service.dart';
import 'package:smart_expense_ai/coach/advice.dart';
import 'package:smart_expense_ai/coach/models.dart';

class CoachSettingsProvider extends ChangeNotifier {
  static const key = 'coach_v1';
  final StorageService storage;
  CoachSettingsProvider(this.storage);
  TipHistory history = TipHistory();
  final _costs = <FixedCost>[];
  List<FixedCost> get costs => List.unmodifiable(_costs);
  final _paid = <String, String>{};
  bool alertsEnabled = true;
  final _alertDays = <String, String>{};
  bool alerted(DateTime day, String? user) =>
      _alertDays[user ?? ''] == formatDate(day);
  Future<void> enableAlerts(bool value) {
    alertsEnabled = value;
    return save();
  }

  Set<String> paidFor(String month) =>
      _paid.keys.where((id) => _paid[id] == month).toSet();
  Future<void> markAlert(DateTime day, String? user) {
    _alertDays.removeWhere((_, date) => date != formatDate(day));
    _alertDays[user ?? ''] = formatDate(day);
    return save();
  }

  Future<void> setPaid(String id, String month, bool paid) {
    if (paid) {
      _paid[id] = month;
    } else {
      _paid.remove(id);
    }
    return save();
  }

  Future<void> put(FixedCost cost) {
    _costs.removeWhere((c) => c.id == cost.id);
    _costs.add(cost);
    return save();
  }

  Future<void> remove(String id) {
    _costs.removeWhere((c) => c.id == id);
    _paid.remove(id);
    return save();
  }

  void _reset() {
    history = TipHistory();
    _costs.clear();
    _paid.clear();
    alertsEnabled = true;
    _alertDays.clear();
  }

  Future<void> clear() {
    _reset();
    return save();
  }

  String _profileKey = key;
  int _revision = 0;
  Future<void> switchProfile(String? user) async {
    _profileKey = '$key:${user ?? ''}';
    _revision++;
    _reset();
    notifyListeners();
    if (user != null) await load();
  }

  Future<void> load() async {
    final revision = ++_revision;
    await _writes;
    if (revision != _revision) return;
    try {
      final raw = await storage.loadString(_profileKey);
      if (revision != _revision) return;
      final data = jsonDecode(raw ?? '{}') as Map;
      _reset();
      alertsEnabled = data['alertsEnabled'] != false;
      _alertDays.addAll(Map<String, String>.from(data['alertDays'] ?? {}));
      if (data['alert'] is String) _alertDays[''] = data['alert'];
      _paid.addAll(Map<String, String>.from(data['paid'] ?? {}));
      for (final item in data['costs'] ?? []) {
        _costs.add(FixedCost.fromJson(item));
      }
      history = TipHistory(Map<String, String>.from(data['until'] ?? {}));
    } on Object {
      if (revision != _revision) return;
      _reset();
    }
    notifyListeners();
  }

  late Future<void> _writes = Future<void>.value();
  Future<void> get saved => _writes;
  Future<void> save() {
    notifyListeners();
    final snapshot = jsonEncode({
      'until': history.until,
      'alertsEnabled': alertsEnabled,
      'alertDays': _alertDays,
      'paid': _paid,
      'costs': _costs,
    });
    final destination = _profileKey;
    final write = _writes.then(
      (_) => storage.saveString(destination, snapshot),
    );
    _writes = write.catchError((Object _) {});
    return write;
  }

  Future<void> hide(Tip tip, DateTime now, {required bool snooze}) {
    history.hide(tip, now, snooze: snooze);
    return save();
  }
}
