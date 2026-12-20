import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/category_rule.dart';
import '../data/default_rules.dart';
import '../repositories/rules_repository.dart';
import '../services/classifier_service.dart';

class RulesProvider extends ChangeNotifier {
  final List<CategoryRule> _userRules = [];

  final List<CategoryRule> _defaultRules = defaultRules;

  final RulesRepository _repository;

  String? _userId;

  Future<void> get saved => _writeQueue;
  Future<void> refreshFromDisk(String user) async {
    final writes = _writeQueue;
    final generation = _loadGeneration;
    await writes;
    final rows = await _repository.getAll(user);
    if (user != _userId ||
        generation != _loadGeneration ||
        writes != _writeQueue) {
      return;
    }
    _userRules
      ..clear()
      ..addAll(rows);
    notifyListeners();
  }

  int _loadGeneration = 0;

  Future<void> _writeQueue = Future<void>.value();

  RulesProvider({
    String? userId,
    List<CategoryRule>? initialUserRules,
    RulesRepository? repository,
    // ignore: prefer_initializing_formals
  }) : _userId = userId,
       _repository = repository ?? RulesRepository() {
    if (initialUserRules != null) {
      _userRules.addAll(
        initialUserRules.map((rule) => rule.copyWith(isUser: true)),
      );
    }
  }

  // Règles utilisateur d'abord, puis règles par défaut
  List<CategoryRule> get rules =>
      List.unmodifiable([..._userRules, ..._defaultRules]);

  String? get userId => _userId;

  // Charger les règles d'un utilisateur
  Future<void> loadForUser(String userId) async {
    final generation = ++_loadGeneration;

    _userId = userId;

    _userRules.clear();
    notifyListeners();

    try {
      final rules = await _repository.getAll(userId);

      if (generation != _loadGeneration || _userId != userId) {
        return;
      }

      _userRules
        ..clear()
        ..addAll(rules.map((rule) => rule.copyWith(isUser: true)));

      notifyListeners();
    } catch (e) {
      debugPrint('Erreur chargement règles (${e.runtimeType})');
      rethrow;
    }
  }

  // Déconnecter l'utilisateur courant
  void clearUser() {
    _loadGeneration++;
    _userId = null;
    _userRules.clear();
    notifyListeners();
  }

  // Exécuter les écritures dans l'ordre
  void _queueWrite(Future<void> Function(String userId) operation) {
    final currentUserId = _userId;

    // Sans utilisateur : fonctionnement en mémoire uniquement.
    if (currentUserId == null) return;

    _writeQueue = _writeQueue.then((_) async {
      if (_userId != currentUserId) return;

      try {
        await operation(currentUserId);
      } catch (e) {
        debugPrint('Erreur sauvegarde règles (${e.runtimeType})');
      }
    });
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

    final userRule = rule.copyWith(keyword: keyword, isUser: true);

    _userRules.add(userRule);

    notifyListeners();

    // SQLite uniquement si un utilisateur est connecté.
    _queueWrite((userId) => _repository.add(userId, userRule));

    return true;
  }

  void removeRule(CategoryRule rule) {
    final removed = _userRules.remove(rule);

    if (removed) {
      notifyListeners();

      _queueWrite((userId) => _repository.delete(userId, rule));
    }
  }

  // Supprimer toutes les règles personnelles
  void resetDefaults() {
    _userRules.clear();

    notifyListeners();

    _queueWrite((userId) => _repository.deleteAll(userId));
  }
}
