
import 'package:flutter/foundation.dart';

import '../models/budget.dart';
import '../services/budget_calc.dart';

class BudgetProvider extends ChangeNotifier {
  final List<Budget> _items;

  BudgetProvider({List<Budget>? initial})
      : _items = List<Budget>.from(initial ?? []);

  // Liste en lecture seule
  List<Budget> get all => List.unmodifiable(_items);

  // Recherche du budget explicitement défini pour un mois
  Budget? _findBudget(String monthKey) {
    try {
      return _items.firstWhere(
        (budget) => budget.month == monthKey,
      );
    } catch (_) {
      return null;
    }
  }

  // Retourne la limite du mois.
  // Valeur par défaut définie dans le contrat M1-04.
  double limitFor(String monthKey) {
    return _findBudget(monthKey)?.limitMad ?? 1800.0;
  }

  // Ajouter ou modifier une limite
  void setLimit(String monthKey, double value) {
    if (value <= 0 || !value.isFinite) {
      throw ArgumentError(
        'La limite du budget doit être strictement positive.',
      );
    }

    final index = _items.indexWhere(
      (budget) => budget.month == monthKey,
    );

    final newBudget = Budget(
      month: monthKey,
      limitMad: value,
    );

    if (index == -1) {
      _items.add(newBudget);
    } else {
      _items[index] = newBudget;
    }

    notifyListeners();
  }

  // Informations métier pour un mois
  BudgetInfo infoFor(String monthKey, double spent) {
    final budget = _findBudget(monthKey);

    // Pas de budget explicitement défini
    if (budget == null) {
      return BudgetCalc.calculate(
        limit: null,
        spent: spent,
      );
    }

    return BudgetCalc.calculate(
      limit: budget.limitMad,
      spent: spent,
    );
  }

  // Ajouter un budget
  void add(Budget budget) {
    if (budget.limitMad <= 0 || !budget.limitMad.isFinite) {
      throw ArgumentError('Budget invalide.');
    }

    if (_findBudget(budget.month) != null) {
      throw ArgumentError('Un budget existe déjà pour ce mois.');
    }

    _items.add(budget);
    notifyListeners();
  }

  // Modifier un budget
  void update(Budget budget) {
    if (budget.limitMad <= 0 || !budget.limitMad.isFinite) {
      throw ArgumentError('Budget invalide.');
    }

    final index = _items.indexWhere(
      (item) => item.month == budget.month,
    );

    if (index == -1) {
      throw ArgumentError('Budget introuvable.');
    }

    _items[index] = budget;
    notifyListeners();
  }

  // Supprimer un budget
  void delete(String monthKey) {
    _items.removeWhere(
      (budget) => budget.month == monthKey,
    );

    notifyListeners();
  }

  // Remplacer tous les budgets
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
  }
}
