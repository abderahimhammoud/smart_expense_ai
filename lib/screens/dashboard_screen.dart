import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../theme/category_style.dart';
import '../utils/formatters.dart';
import '../widgets/summary_card.dart';
import '../widgets/budget_progress_card.dart';
import '../widgets/section_header.dart';

import 'package:provider/provider.dart';

import '../providers/budget_provider.dart';
import '../providers/expense_provider.dart';
import '../services/projection.dart';
import '../services/stats_service.dart';
import '../widgets/empty_state.dart';
import '../services/budget_calc.dart';

/// Displays the monthly financial dashboard using live provider data.
class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key, this.today});

  final DateTime? today;

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  // Selected month.
  DateTime get _today => widget.today ?? DateTime.now();
  late String _month = monthKey(_today);

  // Changes the selected month by the given offset.
  void _changeMonth(int offset) {
    final parts = _month.split('-');

    final year = int.parse(parts[0]);
    final month = int.parse(parts[1]);

    final newDate = DateTime(year, month + offset, 1);

    setState(() {
      _month = monthKey(newDate);
    });
  }

  @override
  Widget build(BuildContext context) {
    // Listen to expense changes.
    final expenses = context.watch<ExpenseProvider>();

    // Listen to budget changes.
    final budgets = context.watch<BudgetProvider>();

    // Retrieve expenses for the selected month.
    final monthList = expenses.expensesOfMonth(_month);

    // Calculate the total monthly expenses.
    final monthSpent = StatsService.total(monthList);

    // Retrieve budget information for the selected month.
    final budgetInfo = budgets.infoFor(_month, monthSpent);

    final projection = projectedEndOfMonth(
      spent: monthSpent,
      today: _today,
      monthKey: _month,
    );

    // Choose a color according to the budget status.
    final budgetColor = budgetInfo.status == BudgetStatus.exceeded
        ? AppTheme.errorColor
        : budgetInfo.status == BudgetStatus.warning
        ? Colors.orange
        : budgetInfo.status == BudgetStatus.none
        ? AppTheme.primaryColor
        : AppTheme.successColor;
    // Retrieve the three highest spending categories.
    final topCategories = StatsService.topCategories(monthList, 3);
    // Sort monthly expenses from newest to oldest.
    final sortedExpenses = monthList.toList();

    sortedExpenses.sort((a, b) => b.date.compareTo(a.date));

    // Retrieve the three most recent expenses.
    final recentExpenses = sortedExpenses.take(3).toList();
    return Scaffold(
      appBar: AppBar(title: const Text('Tableau de bord')),

      body: ListView(
        padding: const EdgeInsets.all(kSpace16),

        children: [
          // Month navigation.
          _buildMonthSelector(context),

          const SizedBox(height: kSpace8),

          // 1. Monthly summary.
          const SectionHeader('Résumé mensuel'),

          SummaryCard(
            title: 'Budget mensuel',
            value: budgetInfo.limit == null
                ? 'Non défini'
                : formatMad(budgetInfo.limit!),
            icon: Icons.account_balance_wallet,
            color: AppTheme.primaryColor,
          ),

          const SizedBox(height: kSpace8),

          SummaryCard(
            title: 'Total dépensé',
            value: formatMad(monthSpent),
            icon: Icons.receipt_long,
            color: AppTheme.secondaryColor,
          ),

          const SizedBox(height: kSpace8),

          SummaryCard(
            title: 'Budget restant',
            value: budgetInfo.remaining == null
                ? 'Non défini'
                : formatMad(budgetInfo.remaining!),
            icon: Icons.savings,
            color: budgetColor,
          ),
          const SizedBox(height: kSpace8),
          BudgetProgressCard(budgetInfo: budgetInfo),
          if (projection != null) ...[
            const SizedBox(height: kSpace8),
            _buildProjectionCard(projection, budgetInfo.limit),
          ],
          const SizedBox(height: kSpace8),

          // 2. Top expense categories.
          const SectionHeader('Catégories principales'),

          Card(
            child: Padding(
              padding: const EdgeInsets.all(kSpace16),
              child: topCategories.isEmpty
                  ? const EmptyState(
                      icon: Icons.pie_chart_outline,
                      message: 'Aucune dépense pour ce mois.',
                    )
                  : Column(
                      children: [
                        for (int i = 0; i < topCategories.length; i++) ...[
                          _buildCategoryRow(
                            topCategories[i].key,
                            topCategories[i].value,
                            monthSpent,
                          ),

                          if (i < topCategories.length - 1)
                            const SizedBox(height: kSpace16),
                        ],
                      ],
                    ),
            ),
          ),

          const SizedBox(height: kSpace16),

          // 3. Recent expenses.
          const SectionHeader('Dernières dépenses'),

          Card(
            child: recentExpenses.isEmpty
                ? const EmptyState(
                    icon: Icons.receipt_long,
                    message: 'Aucune dépense pour ce mois.',
                  )
                : Column(
                    children: [
                      for (int i = 0; i < recentExpenses.length; i++) ...[
                        _buildExpenseTile(
                          recentExpenses[i].description,
                          recentExpenses[i].category,
                          recentExpenses[i].amountMad,
                        ),

                        if (i < recentExpenses.length - 1)
                          const Divider(height: 1),
                      ],
                    ],
                  ),
          ),

          // Bottom space to avoid overlap with the FAB.
          const SizedBox(height: 96),
        ],
      ),
    );
  }

  Widget _buildProjectionCard(double projection, double? limit) {
    final warning = limit != null && projection > limit;
    final color = warning ? AppTheme.warningColor : AppTheme.secondaryColor;
    final style = Theme.of(context).textTheme;

    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(kSpace16),
        child: Row(
          children: [
            Icon(
              warning ? Icons.warning_amber_rounded : Icons.trending_up,
              color: color,
              semanticLabel: warning
                  ? 'Risque de dépassement du budget'
                  : 'Projection de fin de mois',
            ),
            const SizedBox(width: kSpace16),
            Expanded(
              child: Text.rich(
                TextSpan(
                  children: [
                    const TextSpan(text: 'À ce rythme : '),
                    TextSpan(
                      text: formatMad(projection),
                      style: style.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: warning
                            ? AppTheme.errorColor
                            : AppTheme.primaryColor,
                      ),
                    ),
                    const TextSpan(text: ' à la fin du mois'),
                  ],
                ),
                style: style.bodyMedium,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Builds the month navigation selector.
  Widget _buildMonthSelector(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(kSpace8),
        child: Row(
          children: [
            IconButton(
              tooltip: 'Mois précédent',
              icon: const Icon(Icons.chevron_left),
              onPressed: () {
                _changeMonth(-1);
              },
            ),

            Expanded(
              child: Text(
                monthLabel(_month),
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleLarge
                    ?.copyWith(fontWeight: FontWeight.bold),
              ),
            ),

            IconButton(
              tooltip: 'Mois suivant',
              icon: const Icon(Icons.chevron_right),
              onPressed: () {
                _changeMonth(1);
              },
            ),
          ],
        ),
      ),
    );
  }

  // Builds a category row with its amount and progress bar.
  Widget _buildCategoryRow(String category, double amount, double totalSpent) {
    final color = categoryColor(category);

    // Calculate the category's share of total expenses.
    final double ratio = totalSpent > 0
        ? (amount / totalSpent).clamp(0.0, 1.0).toDouble()
        : 0.0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(categoryIcon(category), color: color),

            const SizedBox(width: kSpace8),

            Expanded(
              child: Text(
                category,
                style: const TextStyle(fontWeight: FontWeight.w500),
              ),
            ),

            const SizedBox(width: kSpace8),

            Flexible(
              child: Text(
                formatMad(amount),
                textAlign: TextAlign.end,
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),

        const SizedBox(height: kSpace8),

        Row(
          children: [
            Expanded(
              child: LinearProgressIndicator(
                value: ratio,
                minHeight: 8,
                color: color,
                backgroundColor: color.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(8),
              ),
            ),

            const SizedBox(width: kSpace8),

            Text('${(ratio * 100).toStringAsFixed(0)} %'),
          ],
        ),
      ],
    );
  }

  // Builds an adaptive tile for a recent expense.
  Widget _buildExpenseTile(String description, String category, double amount) {
    final color = categoryColor(category);

    return LayoutBuilder(
      builder: (context, constraints) {
        final compact =
            constraints.maxWidth < 420 ||
            MediaQuery.textScalerOf(context).scale(14) > 18.2;

        final amountText = Text(
          formatMad(amount),
          style: const TextStyle(fontWeight: FontWeight.bold),
        );

        return ListTile(
          leading: CircleAvatar(
            backgroundColor: color.withValues(alpha: 0.12),
            child: Icon(categoryIcon(category), color: color),
          ),

          title: Text(description),

          subtitle: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [Text(category), if (compact) amountText],
          ),

          trailing: compact ? null : amountText,
        );
      },
    );
  }
}
