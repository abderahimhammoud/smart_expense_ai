import 'package:flutter/material.dart';

import '../models/expense.dart';

class ExpenseProvider extends ChangeNotifier {
  final List<Expense> _items = [];

  // Getter : consulter les dépenses sans modifier la liste
  List<Expense> get all => List.unmodifiable(_items);

  // Constructeur avec données initiales facultatives
  ExpenseProvider({List<Expense>? initial}) {
    if (initial != null) {
      _items.addAll(initial);
    }
  }

  // Ajouter une dépense
  void add(Expense expense) {
    _items.add(expense);
    notifyListeners();
  }

  // Modifier une dépense existante
  void update(Expense expense) {
    final index = _items.indexWhere((e) => e.id == expense.id);

    if (index != -1) {
      _items[index] = expense;
      notifyListeners();
    }
  }

  // Supprimer une dépense par son ID
  void delete(String id) {
    final initialLength = _items.length;

    _items.removeWhere((e) => e.id == id);

    if (_items.length != initialLength) {
      notifyListeners();
    }
  }

  // Remplacer toutes les dépenses
  void replaceAll(List<Expense> expenses) {
    _items
      ..clear()
      ..addAll(expenses);

    notifyListeners();
  }

  // Récupérer les dépenses d'un mois sans modifier la liste originale
  List<Expense> expensesOfMonth(String monthKey) {
    return List.unmodifiable(
      _items.where((expense) {
        final expenseMonth =
            '${expense.date.year}-${expense.date.month.toString().padLeft(2, '0')}';

        return expenseMonth == monthKey;
      }),
    );
  }
}
