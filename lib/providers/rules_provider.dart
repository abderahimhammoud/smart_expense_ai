import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/category_rule.dart';
import '../data/default_rules.dart';
import '../services/storage_service.dart';
import '../services/classifier_service.dart';

class RulesProvider extends ChangeNotifier {
  final List<CategoryRule> _userRules;

  final List<CategoryRule> _defaultRules = defaultRules;

  final StorageService? _storage;

  RulesProvider({List<CategoryRule>? initialUserRules, this._storage})
    : _userRules = initialUserRules ?? [];

  // Règles utilisateur d'abord, puis règles par défaut
  List<CategoryRule> get rules =>
      List.unmodifiable([..._userRules, ..._defaultRules]);

  Future<void> _save() async {
    if (_storage == null) return;

    try {
      await _storage.saveRules(_userRules);
    } catch (e) {
      debugPrint('Erreur sauvegarde règles : $e');
    }
  }

  bool addUserRule(CategoryRule rule) {
    final keyword = normalize(rule.keyword);
    if (keyword.isEmpty ||
        [..._userRules, ..._defaultRules].any(
          (existing) =>
              existing.category == rule.category &&
              normalize(existing.keyword) == keyword,
        )) {
      return false;
    }

    final userRule = rule.copyWith(isUser: true);

    _userRules.add(userRule);

    notifyListeners();
    unawaited(_save());
    return true;
  }

  void removeRule(CategoryRule rule) {
    final removed = _userRules.remove(rule);

    if (removed) {
      notifyListeners();
      unawaited(_save());
    }
  }

  void resetDefaults() {
    _userRules.clear();

    notifyListeners();
    unawaited(_save());
  }
}
