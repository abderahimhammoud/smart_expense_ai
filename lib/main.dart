import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'theme/app_theme.dart';
import 'screens/home_shell.dart';
import 'data/sample_data.dart';
import 'providers/expense_provider.dart';
import 'providers/budget_provider.dart';
import 'providers/rules_provider.dart';
import 'routes.dart';

void main() {
  runApp(
    // Rend les providers disponibles dans tous les écrans de l'application.
    MultiProvider(
      providers: [
        // Partage la liste des dépenses de l'utilisateur.
        ChangeNotifierProvider(
          create: (_) => ExpenseProvider(initial: sampleExpenses),
        ),
        // Partage le budget global de l'utilisateur.
        ChangeNotifierProvider(create: (_) => BudgetProvider()),

        // Partage les règles personnalisées de catégorisation.
        ChangeNotifierProvider(create: (_) => RulesProvider()),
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

      // Hide the debug banner.
      debugShowCheckedModeBanner: false,

      // Applique le thème partagé défini dans le dossier theme.
      theme: AppTheme.light,

      // Affiche la structure principale de l'application au démarrage.
      home: const HomeShell(),

      // Configure named application routes.
      onGenerateRoute: onGenerateRoute,
    );
  }
}
