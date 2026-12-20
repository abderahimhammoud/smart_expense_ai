import '../widgets/expense_date_picker.dart';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../widgets/financial_overview_card.dart';
import '../providers/expense_provider.dart';

import 'package:smart_expense_ai/routes.dart';
import 'package:smart_expense_ai/theme/app_theme.dart';
import 'package:smart_expense_ai/widgets/modern_bottom_nav.dart';
import 'package:smart_expense_ai/widgets/settings_budget_card.dart';
import 'package:smart_expense_ai/screens/dashboard_screen.dart';
import 'package:smart_expense_ai/screens/expenses_screen.dart';
import 'package:smart_expense_ai/screens/stats_screen.dart';
import 'package:smart_expense_ai/screens/budget_screen.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell>
    with SingleTickerProviderStateMixin {
  late final _entry = AnimationController(
    vsync: this,
    duration: AppMotion.standard,
  );
  late final _slide = Tween(
    begin: const Offset(0, .009),
    end: Offset.zero,
  ).chain(CurveTween(curve: AppMotion.enter)).animate(_entry);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (AppMotion.reduced(context)) {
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
  bool _openingForm = false;
  DateTime? _dashboardMonth;

  Future<void> _addExpense() async {
    if (_openingForm) return;
    _openingForm = true;
    FocusScope.of(context).unfocus();
    try {
      DateTime? selectedDay;
      final month = _dashboardMonth;
      final now = DateTime.now();
      if (_index == 0 &&
          month != null &&
          month.year >= 2020 &&
          month.isBefore(DateTime(now.year, now.month))) {
        selectedDay = await pickExpenseDate(
          context,
          DateTime(month.year, month.month + 1, 0),
        );
        if (!mounted || selectedDay == null) return;
      }
      await Navigator.pushNamed(context, Routes.form, arguments: selectedDay);
    } finally {
      _openingForm = false;
    }
  }

  late final List<Widget> _screens = [
    DashboardScreen(
      onMonthChanged: (month) => _dashboardMonth = month,
      onSeeAll: _showMonth,
      onStatistics: (month) {
        _screens[2] = StatsScreen(key: UniqueKey(), initialMonth: month);
        _selectTab(2);
      },
      onBudget: () => openMonthlyBudget(context),
    ),
    const ExpensesScreen(showAddButton: false),
    const StatsScreen(),
    const BudgetScreen(),
  ];

  void _showMonth(DateTime month) {
    // A fresh list clears any search or filters from the last visit.
    _screens[1] = ExpensesScreen(
      key: UniqueKey(),
      showAddButton: false,
      initialMonth: month,
    );
    _selectTab(1);
  }

  void _selectTab(int index) {
    if (_index == index) return;
    final focus = FocusManager.instance.primaryFocus;
    if (focus?.context?.findAncestorWidgetOfExactType<EditableText>() != null) {
      focus?.unfocus();
    }
    AppMotion.feedback(context);
    setState(() => _index = index);
    if (!AppMotion.reduced(context)) _entry.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    final owner = context.select<ExpenseProvider, String?>((e) => e.userId);
    return ChangeNotifierProvider(
      key: ValueKey(owner),
      create: (_) => BudgetVisibility(owner),
      child: PopScope(
        canPop: _index == 0,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop && _index != 0) _selectTab(0);
        },
        child: Scaffold(
          body: SlideTransition(
            position: _slide,
            child: RepaintBoundary(
              child: IndexedStack(
                index: _index,
                children: [
                  for (final (index, screen) in _screens.indexed)
                    TickerMode(enabled: index == _index, child: screen),
                ],
              ),
            ),
          ),
          bottomNavigationBar: ModernBottomNav(
            selectedIndex: _index,
            onDestinationSelected: _selectTab,
            onAdd: _addExpense,
          ),
        ),
      ),
    );
  }
}
