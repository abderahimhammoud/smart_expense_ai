import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:smart_expense_ai/services/storage_service.dart';
import 'package:smart_expense_ai/coach/advice.dart';
import 'package:smart_expense_ai/coach/models.dart';

class CoachSettingsProvider extends ChangeNotifier {
  static const key = 'coach_v1';
  final StorageService storage;
  CoachSettingsProvider(this.storage);
  TipHistory history = TipHistory();
  Future<void> load() async {
    try {
      final data = jsonDecode(await storage.loadString(key) ?? '{}') as Map;
      history = TipHistory(Map<String, String>.from(data['until'] ?? {}));
    } on Object {
      history = TipHistory();
    }
  }

  Future<void> save() {
    notifyListeners();
    return storage.saveString(key, jsonEncode({'until': history.until}));
  }

  Future<void> hide(Tip tip, DateTime now, {required bool snooze}) {
    history.hide(tip, now, snooze: snooze);
    return save();
  }
}
