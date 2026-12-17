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
  String? alertDay;
  Set<String> paidFor(String month) =>
      _paid.keys.where((id) => _paid[id] == month).toSet();
  Future<void> markAlert(DateTime day) {
    alertDay = formatDate(day);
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
    alertDay = null;
  }

  Future<void> clear() {
    _reset();
    return save();
  }

  Future<void> load() async {
    try {
      final data = jsonDecode(await storage.loadString(key) ?? '{}') as Map;
      _reset();
      alertDay = data['alert'];
      _paid.addAll(Map<String, String>.from(data['paid'] ?? {}));
      for (final item in data['costs'] ?? []) {
        _costs.add(FixedCost.fromJson(item));
      }
      history = TipHistory(Map<String, String>.from(data['until'] ?? {}));
    } on Object {
      _reset();
    }
  }

  Future<void> save() {
    notifyListeners();
    return storage.saveString(
      key,
      jsonEncode({
        'until': history.until,
        'alert': alertDay,
        'paid': _paid,
        'costs': _costs,
      }),
    );
  }

  Future<void> hide(Tip tip, DateTime now, {required bool snooze}) {
    history.hide(tip, now, snooze: snooze);
    return save();
  }
}
