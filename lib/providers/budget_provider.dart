import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/budget.dart';
import '../models/savings_goal.dart';
import '../repositories/plan_repository.dart';
import '../utils/formatters.dart';
import '../repositories/budget_repository.dart';
import '../services/budget_calc.dart';

class BudgetProvider extends ChangeNotifier {
  final List<Budget> _items = [];

  final BudgetRepository _repository;
  final PlanRepository? planStore;
  final DateTime Function() clock;
  final _goals = <SavingsGoal>[];
  List<SavingsGoal> get goals => List.unmodifiable(_goals);
  bool _repeat = false;
  bool get repeatMonthly => _repeat;
  String? _activeMonth;

  Future<void> _commitPlan(
    Future<void> Function(PlanRepository, String) persist,
    VoidCallback apply,
  ) async {
    final user = _userId;
    final generation = _loadGeneration;
    final store = planStore;
    if (!_loaded) throw StateError('Chargement en cours');
    if (store != null && user != null) {
      final task = _writeQueue.then((_) => persist(store, user));
      _writeQueue = task.catchError((Object _) {});
      await task;
    }
    if (generation != _loadGeneration || user != _userId) return;
    apply();
    notifyListeners();
  }

  Future<void> saveGoal(SavingsGoal goal) {
    if (goal.id.isEmpty ||
        goal.name.trim().isEmpty ||
        goal.target <= 0 ||
        goal.saved < 0) {
      throw ArgumentError('Objectif invalide');
    }
    return _commitPlan((store, user) => store.writeGoal(user, goal), () {
      final index = _goals.indexWhere((g) => g.id == goal.id);
      if (index < 0) {
        _goals.add(goal);
      } else {
        _goals[index] = goal;
      }
    });
  }

  Future<void> deleteGoal(String id) => _commitPlan(
    (store, user) => store.removeGoal(user, id),
    () => _goals.removeWhere((g) => g.id == id),
  );

  Future<void> saveMonthlyPlan(
    String month,
    double? amount, {
    required bool repeat,
  }) async {
    if (amount != null && (!amount.isFinite || amount <= 0)) {
      throw ArgumentError('Budget invalide');
    }
    if (planStore == null || _userId == null) {
      _repeat = repeat && amount != null;
      _activeMonth = month;
      if (amount == null) {
        delete(month);
      } else {
        setLimit(month, amount);
      }
      return;
    }
    await _commitPlan(
      (store, user) => store.saveMonth(user, month, amount, repeat),
      () {
        _repeat = repeat && amount != null;
        _activeMonth = month;
        _items.removeWhere((b) => b.month == month);
        if (amount != null) _items.add(Budget(month: month, limitMad: amount));
      },
    );
  }

  Future<void> checkMonth() async {
    final user = _userId;
    final month = monthKey(clock());
    if (!_loaded || user == null || _activeMonth == month) return;
    if (!_repeat || planStore == null) {
      _activeMonth = month;
      notifyListeners();
      return;
    }
    final generation = _loadGeneration;
    final writes = _writeQueue;
    await writes;
    if (generation != _loadGeneration) return;
    final repeat = await planStore!.renew(user, month);
    final budgets = await _repository.getAll(user);
    final limits = await categoryStore?.load(user);
    if (generation != _loadGeneration) return;
    if (writes != _writeQueue) return checkMonth();
    _items
      ..clear()
      ..addAll(budgets);
    if (limits != null) {
      _limits
        ..clear()
        ..addAll(limits);
    }
    _repeat = repeat;
    _activeMonth = month;
    notifyListeners();
  }

  final CategoryLimitRepository? categoryStore;
  final _limits = <String, Map<String, double>>{};

  Map<String, double> categoryLimits(String month) =>
      Map.unmodifiable(_limits[month] ?? const <String, double>{});

  Future<void> setCategoryLimit(
    String month,
    String category,
    double? value,
  ) async {
    if (category.trim().isEmpty ||
        (value != null &&
            (!value.isFinite ||
                value < .01 ||
                value > 100000 ||
                (value * 100 - (value * 100).round()).abs() > 1e-7))) {
      throw ArgumentError('Plafond invalide');
    }
    final generation = _loadGeneration;
    final user = _userId;
    final cents = value == null ? null : (value * 100).round();
    if (!_loaded) throw StateError('Chargement en cours');
    if (user != null && categoryStore != null) {
      final write = _writeQueue.then(
        (_) => categoryStore!.write(user, month, category, cents),
      );
      _writeQueue = write.catchError((Object _) {});
      await write;
    }
    if (generation != _loadGeneration || user != _userId) return;
    if (cents == null) {
      _limits[month]?.remove(category);
    } else {
      (_limits[month] ??= {})[category] = cents / 100;
    }
    notifyListeners();
  }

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
    this.planStore,
    this.clock = DateTime.now,
    this.categoryStore,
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

    _repeat = false;
    _activeMonth = null;
    _goals.clear();
    _limits.clear();
    _items.clear();
    notifyListeners();

    try {
      await _writeQueue;
      if (generation != _loadGeneration) return;
      final month = monthKey(clock());
      final repeat = await planStore?.renew(userId, month) ?? false;
      final goals = await planStore?.goals(userId);
      final budgets = await _repository.getAll(userId);
      final limits = await categoryStore?.load(userId);

      if (generation != _loadGeneration || _userId != userId) {
        return;
      }

      _items
        ..clear()
        ..addAll(budgets);
      if (limits != null) _limits.addAll(limits);
      if (goals != null) _goals.addAll(goals);
      _activeMonth = month;
      _repeat = repeat;
      _loaded = true;

      notifyListeners();
    } catch (e) {
      debugPrint('Erreur chargement budgets (${e.runtimeType})');
      rethrow;
    }
  }

  // Déconnecter l'utilisateur courant
  void clearUser() {
    _loadGeneration++;
    _userId = null;
    _repeat = false;
    _activeMonth = null;
    _goals.clear();
    _limits.clear();
    _items.clear();
    notifyListeners();
  }

  @override
  void dispose() {
    _loadGeneration++;
    super.dispose();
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
        debugPrint('Erreur sauvegarde budgets (${e.runtimeType})');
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
