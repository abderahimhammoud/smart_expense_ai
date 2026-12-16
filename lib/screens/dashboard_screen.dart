import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../theme/category_style.dart';
import '../utils/formatters.dart';
import '../widgets/summary_card.dart';
import '../widgets/budget_alert_banner.dart';
import '../widgets/budget_progress_card.dart';
import '../widgets/section_header.dart';

import 'package:provider/provider.dart';

import '../models/expense.dart';
import '../providers/budget_provider.dart';
import '../providers/expense_provider.dart';
import '../services/projection.dart';
import '../services/stats_service.dart';
import '../widgets/empty_state.dart';
import '../widgets/expense_tile.dart';
import '../services/budget_calc.dart';

/// Displays the monthly financial dashboard using live provider data.
class DashboardScreen extends StatefulWidget {
  const DashboardScreen({
    super.key,
    this.onSeeAll,
    this.reserveFabSpace = false,
    this.today,
  });

  final bool reserveFabSpace;
  final VoidCallback? onSeeAll;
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
        ? AppTheme.warningColor
        : budgetInfo.status == BudgetStatus.none
        ? AppTheme.primaryColor
        : AppTheme.successColor;
    // Retrieve the three highest spending categories.
    final topCategories = StatsService.topCategories(monthList, 3);
    // Sort monthly expenses from newest to oldest.
    final sortedExpenses = monthList.toList();

    sortedExpenses.sort((a, b) {
      final byDate = b.date.compareTo(a.date);
      return byDate != 0 ? byDate : a.id.compareTo(b.id);
    });
    final recentExpenses = sortedExpenses.take(5);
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
          BudgetAlertBanner(budgetInfo: budgetInfo),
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
          Row(
            children: [
              const Expanded(child: SectionHeader('Dernières dépenses')),
              if (recentExpenses.isNotEmpty && widget.onSeeAll != null)
                TextButton.icon(
                  onPressed: widget.onSeeAll,
                  icon: const Icon(Icons.chevron_right),
                  iconAlignment: IconAlignment.end,
                  label: const Text('Voir tout'),
                ),
            ],
          ),
          if (recentExpenses.isEmpty)
            const Card(
              child: EmptyState(
                icon: Icons.receipt_long,
                message: 'Aucune dépense pour ce mois.',
              ),
            )
          else
            for (final expense in recentExpenses)
              _RecentExpense(key: ValueKey(expense.id), expense: expense),

          // Bottom space to avoid overlap with the FAB.
          if (widget.reserveFabSpace) const SizedBox(height: 96),
        ],
      ),
    );
  }

  Widget _buildProjectionCard(double projection, double? limit) {
    final colors = Theme.of(context).colorScheme;
    final warning = limit != null && projection > limit;
    final color = warning ? colors.budgetWarning : colors.secondary;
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
                        color: warning ? colors.error : colors.budgetPrimary,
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
    final colors = Theme.of(context).colorScheme;
    final base = categoryColor(category);
    final color = colors.brightness == Brightness.dark
        ? Color.lerp(base, colors.onSurface, 0.5)!
        : base;

    // Calculate the category's share of total expenses.
    final double ratio = totalSpent > 0
        ? (amount / totalSpent).clamp(0.0, 1.0).toDouble()
        : 0.0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: kSpace8,
          runSpacing: kSpace8,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(categoryIcon(category), color: color),
                const SizedBox(width: kSpace8),
                Flexible(
                  child: Text(
                    category,
                    style: const TextStyle(fontWeight: FontWeight.w500),
                  ),
                ),
              ],
            ),
            Text(
              formatMad(amount),
              style: const TextStyle(fontWeight: FontWeight.bold),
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
}

// ExpenseTile places the amount beside the description. Keep both readable
// when a large amount or enlarged text needs more than the available width.
class _RecentExpense extends StatelessWidget {
  const _RecentExpense({super.key, required this.expense});

  final Expense expense;

  @override
  Widget build(BuildContext context) {
    final tile = ExpenseTile(expense: expense);
    final scaler = MediaQuery.textScalerOf(context);
    final amount = TextPainter(
      text: TextSpan(
        text: formatMad(expense.amountMad),
        style: Theme.of(context).textTheme.bodyMedium
            ?.copyWith(fontWeight: FontWeight.bold),
      ),
      textDirection: Directionality.of(context),
      textScaler: scaler,
    )..layout();
    // Card margins, ListTile padding, avatar and gaps, then space for the date.
    final minWidth = 136 + scaler.scale(80) + amount.width;
    amount.dispose();

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth >= minWidth) return tile;
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: SizedBox(width: minWidth, child: tile),
        );
      },
    );
  }
}
