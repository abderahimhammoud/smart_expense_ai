
import 'package:flutter/material.dart';
import '../models/category_rule.dart';
import '../data/default_rules.dart';

class RulesProvider extends ChangeNotifier {
  // Règles créées par l'utilisateur
  final List<CategoryRule> _userRules = [];

  // Règles par défaut : ajoutées dans M1-05
  final List<CategoryRule> _defaultRules = defaultRules;

  // Getter : règles utilisateur d'abord, puis règles par défaut
  List<CategoryRule> get rules => List.unmodifiable([
        ..._userRules,
        ..._defaultRules,
      ]);

  // Ajouter une règle utilisateur
  void addUserRule(CategoryRule rule) {
    final userRule = rule.copyWith(isUser: true);

    _userRules.add(userRule);
    notifyListeners();
  }

  // Supprimer une règle utilisateur
  void removeRule(CategoryRule rule) {
    final removed = _userRules.remove(rule);

    if (removed) {
      notifyListeners();
    }
  }

  // Réinitialiser les règles personnalisées
  // Les règles par défaut sont conservées
  void resetDefaults() {
    _userRules.clear();
    notifyListeners();
  }
}
