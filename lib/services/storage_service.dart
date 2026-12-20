import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/expense.dart';
import '../models/budget.dart';
import '../models/category_rule.dart';

class StorageService {
  Future<void> Function()? onClearScans;
  static const String _expensesKey = 'expenses_v1';
  static const String _budgetsKey = 'budgets_v1';
  static const String _rulesKey = 'rules_v1';

  // ---------------- EXPENSES ----------------

  Future<bool> hasSavedExpenses() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.containsKey(_expensesKey);
  }

  Future<void> saveExpenses(List<Expense> expenses) async {
    final prefs = await SharedPreferences.getInstance();

    final data = expenses.map((e) => e.toJson()).toList();

    await prefs.setString(_expensesKey, jsonEncode(data));
  }

  Future<List<Expense>> loadExpenses() async {
    final prefs = await SharedPreferences.getInstance();
    final data = prefs.getString(_expensesKey);

    if (data == null) return [];

    try {
      final decoded = jsonDecode(data) as List;

      return decoded.map((item) {
        return Expense.fromJson(Map<String, dynamic>.from(item as Map));
      }).toList();
    } catch (_) {
      return [];
    }
  }

  // ---------------- BUDGETS ----------------

  Future<void> saveBudgets(List<Budget> budgets) async {
    final prefs = await SharedPreferences.getInstance();

    final data = budgets.map((budget) => budget.toJson()).toList();

    await prefs.setString(_budgetsKey, jsonEncode(data));
  }

  Future<List<Budget>> loadBudgets() async {
    final prefs = await SharedPreferences.getInstance();
    final data = prefs.getString(_budgetsKey);

    if (data == null) return [];

    try {
      final decoded = jsonDecode(data) as List;

      return decoded.map((item) {
        return Budget.fromJson(Map<String, dynamic>.from(item as Map));
      }).toList();
    } catch (_) {
      return [];
    }
  }

  // ---------------- USER RULES ----------------

  Future<void> saveRules(List<CategoryRule> rules) async {
    final prefs = await SharedPreferences.getInstance();

    // On sauvegarde uniquement les règles créées par l'utilisateur.
    final userRules = rules.where((rule) => rule.isUser).toList();

    final data = userRules.map((rule) => rule.toJson()).toList();

    await prefs.setString(_rulesKey, jsonEncode(data));
  }

  Future<List<CategoryRule>> loadRules() async {
    final prefs = await SharedPreferences.getInstance();
    final data = prefs.getString(_rulesKey);

    if (data == null) return [];

    try {
      final decoded = jsonDecode(data) as List;

      return decoded.map((item) {
        return CategoryRule.fromJson(Map<String, dynamic>.from(item as Map));
      }).toList();
    } catch (_) {
      return [];
    }
  }

  // ---------------- GENERIC STRING ----------------

  Future<void> saveString(String key, String value) async {
    final prefs = await SharedPreferences.getInstance();
    if (!await prefs.setString(key, value)) {
      throw StateError('Impossible d’enregistrer les données.');
    }
  }

  Future<String?> loadString(String key) async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(key);
  }

  // ---------------- CLEAR ----------------

  Future<void> clearAll() async {
    final prefs = await SharedPreferences.getInstance();

    await prefs.remove(_expensesKey);
    await prefs.remove(_budgetsKey);
    await prefs.remove(_rulesKey);
    await onClearScans?.call();
    await prefs.remove('photo_expense_v1');
  }
}
