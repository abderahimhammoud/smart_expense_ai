import 'package:flutter/material.dart';

import 'package:smart_expense_ai/routes.dart';
import 'package:smart_expense_ai/screens/dashboard_screen.dart';
import 'package:smart_expense_ai/screens/expenses_screen.dart';
import 'package:smart_expense_ai/screens/stats_screen.dart';
import 'package:smart_expense_ai/screens/settings_screen.dart';
import 'package:smart_expense_ai/theme/app_theme.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  // Index of the selected navigation destination.
  int _index = 0;

  final List<Widget> _otherScreens = [
    ExpensesScreen(),
    StatsScreen(),
    SettingsScreen(),
  ];

  void _selectTab(int index) => setState(() => _index = index);

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    // In short landscape views the floating button covers much of the content.
    final dockAction = size.height < 480 && size.width >= 700;
    // ExpensesScreen already provides its own add button.
    final addButton = _index == 1
        ? null
        : FloatingActionButton.extended(
            heroTag: 'home_shell_add_expense',
            onPressed: () {
              Navigator.pushNamed(context, Routes.form);
            },
            icon: const Icon(Icons.add),
            label: const Text('Ajouter'),
          );

    // Bottom navigation bar.
    final navigation = NavigationBar(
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
    );

    return Scaffold(
      body: IndexedStack(
        index: _index,
        children: [
          DashboardScreen(
            onSeeAll: () => _selectTab(1),
            reserveFabSpace: !dockAction,
          ),
          ..._otherScreens,
        ],
      ),
      floatingActionButton: dockAction ? null : addButton,
      bottomNavigationBar: dockAction && addButton != null
          ? Row(
              children: [
                Expanded(child: navigation),
                SafeArea(
                  top: false,
                  left: false,
                  minimum: const EdgeInsets.symmetric(horizontal: kSpace16),
                  child: addButton,
                ),
              ],
            )
          : navigation,
    );
  }
}
