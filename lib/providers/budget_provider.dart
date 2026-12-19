import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/budget.dart';
import '../repositories/budget_repository.dart';
import '../services/budget_calc.dart';

class BudgetProvider extends ChangeNotifier {
  final List<Budget> _items = [];

  final BudgetRepository _repository;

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
    _items
      ..clear()
      ..addAll(rows);
    notifyListeners();
  }

  int _loadGeneration = 0;

  Future<void> _writeQueue = Future<void>.value();

  BudgetProvider({
    String? userId,
    List<Budget>? initial,
    BudgetRepository? repository,
    // ignore: prefer_initializing_formals
  }) : _userId = userId,
       _repository = repository ?? BudgetRepository() {
    if (initial != null) {
      _items.addAll(initial);
    }
  }

  List<Budget> get all => List.unmodifiable(_items);

  String? get userId => _userId;
  bool _loaded = true;
  bool get loaded => _loaded;

  Budget? _findBudget(String monthKey) {
    try {
      return _items.firstWhere((budget) => budget.month == monthKey);
    } catch (_) {
      return null;
    }
  }

  // Charger les budgets d'un utilisateur
  Future<void> loadForUser(String userId) async {
    final generation = ++_loadGeneration;
    _loaded = false;

    _userId = userId;

    _items.clear();
    notifyListeners();

    try {
      final budgets = await _repository.getAll(userId);

      if (generation != _loadGeneration || _userId != userId) {
        return;
      }

      _items
        ..clear()
        ..addAll(budgets);
      _loaded = true;

      notifyListeners();
    } catch (e) {
      debugPrint('Erreur chargement budgets : $e');
      rethrow;
    }
  }

  // Déconnecter l'utilisateur courant
  void clearUser() {
    _loadGeneration++;
    _userId = null;
    _items.clear();
    notifyListeners();
  }

  // Exécuter les écritures dans l'ordre
  void _queueWrite(Future<void> Function(String userId) operation) {
    final currentUserId = _userId;

    if (currentUserId == null) return;

    _writeQueue = _writeQueue.then((_) async {
      if (_userId != currentUserId) return;

      try {
        await operation(currentUserId);
      } catch (e) {
        debugPrint('Erreur sauvegarde budgets : $e');
      }
    });
  }

  double limitFor(String monthKey) {
    return _findBudget(monthKey)?.limitMad ?? 1800.0;
  }

  void setLimit(String monthKey, double value) {
    if (value <= 0 || !value.isFinite) {
      throw ArgumentError(
        'La limite du budget doit être strictement positive.',
      );
    }

    final newBudget = Budget(month: monthKey, limitMad: value);

    final index = _items.indexWhere((budget) => budget.month == monthKey);

    if (index == -1) {
      _items.add(newBudget);
    } else {
      _items[index] = newBudget;
    }

    notifyListeners();

    _queueWrite((userId) => _repository.setBudget(userId, newBudget));
  }

  BudgetInfo infoFor(String monthKey, double spent) {
    final budget = _findBudget(monthKey);

    if (budget == null) {
      return BudgetCalc.calculate(limit: null, spent: spent);
    }

    return BudgetCalc.calculate(limit: budget.limitMad, spent: spent);
  }

  void add(Budget budget) {
    if (budget.limitMad <= 0 || !budget.limitMad.isFinite) {
      throw ArgumentError('Budget invalide.');
    }

    if (_findBudget(budget.month) != null) {
      throw ArgumentError('Un budget existe déjà pour ce mois.');
    }

    _items.add(budget);
    notifyListeners();

    _queueWrite((userId) => _repository.setBudget(userId, budget));
  }

  void update(Budget budget) {
    if (budget.limitMad <= 0 || !budget.limitMad.isFinite) {
      throw ArgumentError('Budget invalide.');
    }

    final index = _items.indexWhere((item) => item.month == budget.month);

    if (index == -1) {
      throw ArgumentError('Budget introuvable.');
    }

    _items[index] = budget;
    notifyListeners();

    _queueWrite((userId) => _repository.setBudget(userId, budget));
  }

  void delete(String monthKey) {
    final oldLength = _items.length;

    _items.removeWhere((budget) => budget.month == monthKey);

    if (_items.length != oldLength) {
      notifyListeners();

      _queueWrite((userId) => _repository.delete(userId, monthKey));
    }
  }

  void replaceAll(List<Budget> budgets) {
    if (budgets.any(
      (budget) => budget.limitMad <= 0 || !budget.limitMad.isFinite,
    )) {
      throw ArgumentError('Un ou plusieurs budgets sont invalides.');
    }

    final budgetsToSave = List<Budget>.from(budgets);

    _items
      ..clear()
      ..addAll(budgetsToSave);

    notifyListeners();

    _queueWrite((userId) async {
      await _repository.deleteAll(userId);

      for (final budget in budgetsToSave) {
        await _repository.setBudget(userId, budget);
      }
    });
  }
}
