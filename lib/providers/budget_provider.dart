import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/budget.dart';
import '../services/budget_calc.dart';
import '../services/storage_service.dart';

class BudgetProvider extends ChangeNotifier {
  final List<Budget> _items;

  final StorageService? _storage;

  BudgetProvider({List<Budget>? initial, this._storage})
    : _items = initial ?? [];

  List<Budget> get all => List.unmodifiable(_items);

  Budget? _findBudget(String monthKey) {
    try {
      return _items.firstWhere((budget) => budget.month == monthKey);
    } catch (_) {
      return null;
    }
  }

  Future<void> _save() async {
    if (_storage == null) return;

    try {
      await _storage.saveBudgets(_items);
    } catch (e) {
      debugPrint('Erreur sauvegarde budgets : $e');
    }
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

    final index = _items.indexWhere((budget) => budget.month == monthKey);

    final newBudget = Budget(month: monthKey, limitMad: value);

    if (index == -1) {
      _items.add(newBudget);
    } else {
      _items[index] = newBudget;
    }

    notifyListeners();
    unawaited(_save());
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
    unawaited(_save());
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
    unawaited(_save());
  }

  void delete(String monthKey) {
    final oldLength = _items.length;

    _items.removeWhere((budget) => budget.month == monthKey);

    if (_items.length != oldLength) {
      notifyListeners();
      unawaited(_save());
    }
  }

  void replaceAll(List<Budget> budgets) {
    if (budgets.any(
      (budget) => budget.limitMad <= 0 || !budget.limitMad.isFinite,
    )) {
      throw ArgumentError('Un ou plusieurs budgets sont invalides.');
    }

    _items
      ..clear()
      ..addAll(budgets);

    notifyListeners();
    unawaited(_save());
  }
}
