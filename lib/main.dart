import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'theme/app_theme.dart';
import 'screens/home_shell.dart';
import 'data/sample_data.dart';
import 'providers/expense_provider.dart';
import 'providers/budget_provider.dart';
import 'providers/rules_provider.dart';
import 'services/storage_service.dart';
import 'routes.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Service de persistance
  final storage = StorageService();

  // Vérifier si des dépenses ont déjà été enregistrées
  final hasSavedExpenses = await storage.hasSavedExpenses();

  // Charger les données
  final expenses = hasSavedExpenses
      ? await storage.loadExpenses()
      : sampleExpenses;

  final budgets = await storage.loadBudgets();
  final userRules = await storage.loadRules();

  // Premier lancement : enregistrer les données d'exemple
  if (!hasSavedExpenses) {
    await storage.saveExpenses(expenses);
  }

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(
          create: (_) => ExpenseProvider(initial: expenses, storage: storage),
        ),
        ChangeNotifierProvider(
          create: (_) => BudgetProvider(initial: budgets, storage: storage),
        ),
        ChangeNotifierProvider(
          create: (_) =>
              RulesProvider(initialUserRules: userRules, storage: storage),
        ),
      ],
      child: const MyApp(),
    ),
  );
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Smart Expense',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      home: const HomeShell(),
      onGenerateRoute: onGenerateRoute,
    );
  }
}
