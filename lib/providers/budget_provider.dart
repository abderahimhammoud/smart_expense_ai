
import 'package:flutter/material.dart';
import '../models/budget.dart';

class BudgetProvider extends ChangeNotifier {
  final List<Budget> _items = [];

  BudgetProvider({List<Budget>? initial}) {
    if (initial != null) {
      _items.addAll(initial);
    }
  }

  // Retourner la limite d'un mois
  // Si aucun budget n'existe, retourner 1800 MAD
  double limitFor(String monthKey) {
    for (final budget in _items) {
      if (budget.month == monthKey) {
        return budget.limitMad;
      }
    }

    return 1800.0;
  }

  // Ajouter ou modifier la limite d'un mois
  void setLimit(String monthKey, double value) {
    if (value <= 0) {
      throw ArgumentError('Budget must be greater than zero');
    }

    final index = _items.indexWhere(
      (budget) => budget.month == monthKey,
    );

    final newBudget = Budget(
      month: monthKey,
      limitMad: value,
    );

    if (index != -1) {
      _items[index] = newBudget;
    } else {
      _items.add(newBudget);
    }

    notifyListeners();
  }
}
