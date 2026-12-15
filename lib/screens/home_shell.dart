import 'package:flutter/material.dart';

import 'package:smart_expense_ai/routes.dart';
import 'package:smart_expense_ai/screens/dashboard_screen.dart';
import 'package:smart_expense_ai/screens/expenses_screen.dart';
import 'package:smart_expense_ai/screens/stats_screen.dart';
import 'package:smart_expense_ai/screens/settings_screen.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  // Index of the selected navigation destination.
  int _index = 0;

  // Main screens of the application.
  late final List<Widget> _screens = [
    DashboardScreen(onSeeAll: () => _selectTab(1)),
    ExpensesScreen(),
    StatsScreen(),
    SettingsScreen(),
  ];

  void _selectTab(int index) => setState(() => _index = index);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // Keeps the state of each screen.
      body: IndexedStack(index: _index, children: _screens),

      // ExpensesScreen already provides its own add button.
      floatingActionButton: _index == 1
          ? null
          : FloatingActionButton.extended(
              heroTag: 'home_shell_add_expense',
              onPressed: () {
                Navigator.pushNamed(context, Routes.form);
              },
              icon: const Icon(Icons.add),
              label: const Text('Ajouter'),
            ),

      // Bottom navigation bar.
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,

        onDestinationSelected: _selectTab,

        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home),
            label: 'Accueil',
          ),

          NavigationDestination(
            icon: Icon(Icons.receipt_long_outlined),
            selectedIcon: Icon(Icons.receipt_long),
            label: 'Dépenses',
          ),

          NavigationDestination(
            icon: Icon(Icons.bar_chart_outlined),
            selectedIcon: Icon(Icons.bar_chart),
            label: 'Statistiques',
          ),

          NavigationDestination(
            icon: Icon(Icons.settings_outlined),
            selectedIcon: Icon(Icons.settings),
            label: 'Paramètres',
          ),
        ],
      ),
    );
  }
}
