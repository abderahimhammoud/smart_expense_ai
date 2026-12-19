import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/expense.dart';
import '../repositories/expense_repository.dart';

class ExpenseProvider extends ChangeNotifier {
  final List<Expense> _items = [];

  final ExpenseRepository _repository;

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

  ExpenseProvider({
    String? userId,
    List<Expense>? initial,
    ExpenseRepository? repository,
    // ignore: prefer_initializing_formals
  }) : _userId = userId,
       _repository = repository ?? ExpenseRepository() {
    if (initial != null) {
      _items.addAll(initial);
    }
  }

  // Liste en lecture seule
  List<Expense> get all => List.unmodifiable(_items);

  String? get userId => _userId;
  bool _loaded = true;
  bool get loaded => _loaded;

  // Charger les dépenses d'un utilisateur
  Future<void> loadForUser(String userId) async {
    final generation = ++_loadGeneration;
    _loaded = false;

    _userId = userId;

    _items.clear();
    notifyListeners();

    try {
      final expenses = await _repository.getAll(userId);

      // Ignorer un chargement devenu obsolète
      if (generation != _loadGeneration || _userId != userId) {
        return;
      }

      _items
        ..clear()
        ..addAll(expenses);
      _loaded = true;

      notifyListeners();
    } catch (e) {
      debugPrint('Erreur chargement dépenses : $e');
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
    final userId = _userId;

    // Pas de sauvegarde SQLite sans utilisateur connecté
    if (userId == null) return;

    _writeQueue = _writeQueue.then((_) async {
      // Ne pas exécuter une ancienne écriture après un changement
      // d'utilisateur.
      if (_userId != userId) return;

      try {
        await operation(userId);
      } catch (e) {
        debugPrint('Erreur sauvegarde dépenses : $e');
      }
    });
  }

  // Ajouter une dépense
  Future<void> addBatch(List<Expense> entries) {
    final user = _userId;
    final write = _writeQueue.then((_) async {
      if (user != _userId) throw StateError('Session terminée');
      if (user != null) await _repository.addBatch(user, entries);
      if (user != _userId) return;
      _items.addAll(entries);
      notifyListeners();
    });
    _writeQueue = write.catchError((Object _) {});
    return write;
  }

  void add(Expense expense) {
    _items.add(expense);
    notifyListeners();

    _queueWrite((userId) => _repository.add(userId, expense));
  }

  // Modifier une dépense
  void update(Expense expense) {
    final index = _items.indexWhere((e) => e.id == expense.id);

    if (index == -1) return;

    _items[index] = expense;
    notifyListeners();

    _queueWrite((userId) => _repository.update(userId, expense));
  }

  // Supprimer une dépense
  void delete(String id) {
    final initialLength = _items.length;

    _items.removeWhere((e) => e.id == id);

    if (_items.length != initialLength) {
      notifyListeners();

      _queueWrite((userId) => _repository.delete(userId, id));
    }
  }

  // Remplacer toutes les dépenses
  void replaceAll(List<Expense> expenses) {
    final expensesToSave = List<Expense>.from(expenses);

    _items
      ..clear()
      ..addAll(expensesToSave);

    notifyListeners();

    _queueWrite((userId) async {
      await _repository.deleteAll(userId);

      for (final expense in expensesToSave) {
        await _repository.add(userId, expense);
      }
    });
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
