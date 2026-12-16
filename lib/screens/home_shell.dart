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

class _HomeShellState extends State<HomeShell>
    with SingleTickerProviderStateMixin {
  late final _entry = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 320),
  );
  late final _slide = Tween(
    begin: const Offset(0, .025),
    end: Offset.zero,
  ).chain(CurveTween(curve: Curves.easeOutCubic)).animate(_entry);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _entry.value = 1;
    } else if (_entry.isDismissed) {
      _entry.forward();
    }
  }

  @override
  void dispose() {
    _entry.dispose();
    super.dispose();
  }

  // Index of the selected navigation destination.
  int _index = 0;

  final List<Widget> _otherScreens = [
    ExpensesScreen(showAddButton: false),
    StatsScreen(),
    SettingsScreen(),
  ];

  void _selectTab(int index) {
    if (_index == index) return;
    setState(() => _index = index);
    if (!MediaQuery.disableAnimationsOf(context)) _entry.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 620;
    final addButton = FloatingActionButton.extended(
      heroTag: 'home_shell_add_expense',
      tooltip: 'Ajouter une dépense',
      onPressed: () => Navigator.pushNamed(context, Routes.form),
      isExtended: wide,
      icon: const Icon(Icons.add),
      label: const Text('Ajouter'),
    );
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
      body: SlideTransition(
        position: _slide,
        child: FadeTransition(
          opacity: _entry,
          child: IndexedStack(
            index: _index,
            children: [
              DashboardScreen(onSeeAll: () => _selectTab(1)),
              ..._otherScreens,
            ],
          ),
        ),
      ),
      bottomNavigationBar: Material(
        color: Theme.of(context).colorScheme.surface,
        child: Row(
          children: [
            Expanded(child: navigation),
            SafeArea(
              top: false,
              left: false,
              minimum: const EdgeInsets.only(right: 10),
              child: addButton,
            ),
          ],
        ),
      ),
    );
  }
}
