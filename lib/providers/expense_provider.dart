import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/expense.dart';
import '../services/storage_service.dart';

class ExpenseProvider extends ChangeNotifier {
  final List<Expense> _items;

  final StorageService? _storage;

  ExpenseProvider({List<Expense>? initial, this._storage})
    : _items = initial ?? [];
  // Liste en lecture seule
  List<Expense> get all => List.unmodifiable(_items);

  // Sauvegarde automatique
  Future<void> _save() async {
    if (_storage == null) return;

    try {
      await _storage.saveExpenses(_items);
    } catch (e) {
      debugPrint('Erreur sauvegarde dépenses : $e');
    }
  }

  // Ajouter une dépense
  void add(Expense expense) {
    _items.add(expense);
    notifyListeners();
    unawaited(_save());
  }

  // Modifier une dépense
  void update(Expense expense) {
    final index = _items.indexWhere((e) => e.id == expense.id);

    if (index != -1) {
      _items[index] = expense;
      notifyListeners();
      unawaited(_save());
    }
  }

  // Supprimer une dépense
  void delete(String id) {
    final initialLength = _items.length;

    _items.removeWhere((e) => e.id == id);

    if (_items.length != initialLength) {
      notifyListeners();
      unawaited(_save());
    }
  }

  // Remplacer toutes les dépenses
  void replaceAll(List<Expense> expenses) {
    _items
      ..clear()
      ..addAll(expenses);

    notifyListeners();
    unawaited(_save());
  }

  // Dépenses d'un mois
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
