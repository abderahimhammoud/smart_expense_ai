import '../widgets/brand.dart';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/expense_provider.dart';
import '../services/stats_service.dart';
import '../theme/app_theme.dart';
import '../theme/category_style.dart';
import '../utils/formatters.dart';
import '../widgets/empty_state.dart';
import '../widgets/section_header.dart';
import '../widgets/spending_panel.dart';

class StatsScreen extends StatefulWidget {
  const StatsScreen({super.key});

  @override
  State<StatsScreen> createState() => _StatsScreenState();
}

class _StatsScreenState extends State<StatsScreen> {
  late String _monthA;
  late String _monthB;

  @override
  void initState() {
    super.initState();

    final now = DateTime.now();

    _monthB = monthKey(now);
    _monthA = monthKey(DateTime(now.year, now.month - 1, 1));
  }

  // Generate the current month and the previous 23 months.
  List<String> get _availableMonths {
    final now = DateTime.now();

    return List.generate(
      24,
      (index) => monthKey(DateTime(now.year, now.month - index, 1)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final expenseProvider = context.watch<ExpenseProvider>();

    // Selected month's expenses.
    final expenses = expenseProvider.expensesOfMonth(_monthB);

    // Calculate category totals using StatsService.
    final categoryTotals = StatsService.totalsByCategory(expenses);

    final categories = categoryTotals.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    // Calculate the general total using StatsService.
    final total = StatsService.total(expenses);

    // Expenses for the two comparison periods.
    final expensesA = expenseProvider.expensesOfMonth(_monthA);
    final expensesB = expenseProvider.expensesOfMonth(_monthB);

    // Compare periods using StatsService.
    final comparisons = StatsService.comparePeriods(expensesA, expensesB)
      ..sort((a, b) {
        final amountA = a.amountA > a.amountB ? a.amountA : a.amountB;

        final amountB = b.amountA > b.amountB ? b.amountA : b.amountB;

        return amountB.compareTo(amountA);
      });

    return Scaffold(
      appBar: brandBar(context, 'Statistiques'),
      body: ListView(
        padding: pageInsets(context),
        children: [
          // 1. MONTH SELECTION
          const SectionHeader('Vue générale'),

          _buildMonthSelector(
            label: 'Mois analysé',
            selectedMonth: _monthB,
            onChanged: (value) {
              setState(() {
                _monthB = value;
              });
            },
          ),

          const SizedBox(height: kSpace16),

          // 2. GENERAL TOTAL
          SpendingPanel(
            total: total,
            categories: [
              if (total > 0)
                for (final entry in categories)
                  (categoryColor(entry.key), entry.value / total),
            ],
          ),

          const SizedBox(height: kSpace16),

          // 3. CATEGORY STATISTICS
          const SectionHeader('Dépenses par catégorie'),

          if (expenses.isEmpty)
            const EmptyState(
              icon: Icons.bar_chart,
              message: 'Aucune dépense pour ce mois.',
            )
          else ...[
            Text(
              '${categories.length} catégories',
              style: Theme.of(context).textTheme.bodySmall,
            ),

            const SizedBox(height: kSpace8),

            ...categories.map(
              (category) => _buildCategoryCard(category, total),
            ),
          ],

          const SizedBox(height: kSpace16),

          // 4. PERIOD COMPARISON
          const SectionHeader('Comparaison des périodes'),

          _buildComparisonSection(comparisons, expensesA, expensesB),

          const SizedBox(height: kSpace24),
        ],
      ),
    );
  }

  // MONTH SELECTOR
  Widget _buildMonthSelector({
    required String label,
    required String selectedMonth,
    required ValueChanged<String> onChanged,
  }) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(kSpace16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: Theme.of(context).textTheme.titleSmall),

            const SizedBox(height: kSpace8),

            DropdownButtonFormField<String>(
              key: ValueKey(selectedMonth),
              initialValue: selectedMonth,
              isExpanded: true,
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.calendar_month),
              ),
              items: _availableMonths.map((month) {
                return DropdownMenuItem<String>(
                  value: month,
                  child: Text(monthLabel(month)),
                );
              }).toList(),
              onChanged: (value) {
                if (value != null) {
                  onChanged(value);
                }
              },
            ),
          ],
        ),
      ),
    );
  }

  // CATEGORY CARD
  Widget _buildCategoryCard(MapEntry<String, double> category, double total) {
    final theme = Theme.of(context);

    final name = category.key;
    final amount = category.value;

    // Prevent division by zero.
    final percentage = total > 0 ? (amount / total) * 100 : 0.0;

    final ratio = (percentage / 100).clamp(0.0, 1.0);
    final color = categoryColor(name);

    return Card(
      margin: const EdgeInsets.only(bottom: kSpace8),
      child: Padding(
        padding: const EdgeInsets.all(kSpace16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              spacing: 12,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(categoryIcon(name), color: color),
                    const SizedBox(width: kSpace8),
                    Flexible(
                      child: Text(name, style: theme.textTheme.titleMedium),
                    ),
                  ],
                ),

                Text(
                  formatMad(amount),
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),

            const SizedBox(height: kSpace16),

            Row(
              children: [
                Expanded(
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0, end: ratio),
                    duration: MediaQuery.disableAnimationsOf(context)
                        ? Duration.zero
                        : const Duration(milliseconds: 580),
                    curve: Curves.easeOutCubic,
                    builder: (_, value, _) => LinearProgressIndicator(
                      value: value,
                      minHeight: 9,
                      color: color,
                      backgroundColor:
                          theme.colorScheme.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),

                const SizedBox(width: 12),

                Text(
                  '${percentage.toStringAsFixed(1).replaceAll('.', ',')}%',
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // COMPARISON SECTION
  Widget _buildComparisonSection(
    List<ComparisonRow> comparisons,
    List<dynamic> expensesA,
    List<dynamic> expensesB,
  ) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(kSpace16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Choisissez deux périodes',
              style: Theme.of(context).textTheme.titleMedium,
            ),

            const SizedBox(height: kSpace16),

            _buildMonthSelector(
              label: 'Période A',
              selectedMonth: _monthA,
              onChanged: (value) {
                setState(() {
                  _monthA = value;
                });
              },
            ),

            const SizedBox(height: kSpace8),

            _buildMonthSelector(
              label: 'Période B',
              selectedMonth: _monthB,
              onChanged: (value) {
                setState(() {
                  _monthB = value;
                });
              },
            ),

            const SizedBox(height: kSpace16),

            Text(
              '${monthLabel(_monthA)}  →  ${monthLabel(_monthB)}',
              style: Theme.of(context).textTheme.titleSmall
                  ?.copyWith(fontWeight: FontWeight.bold),
            ),

            const SizedBox(height: kSpace16),

            if (comparisons.isEmpty)
              const EmptyState(
                icon: Icons.compare_arrows,
                message: 'Aucune dépense à comparer pour ces périodes.',
              )
            else ...[
              _buildComparisonTable(comparisons),

              const SizedBox(height: kSpace16),

              _buildComparisonSynthesis(comparisons),
            ],
          ],
        ),
      ),
    );
  }

  // COMPARISON TABLE
  Widget _buildComparisonTable(List<ComparisonRow> comparisons) {
    final theme = Theme.of(context);

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: DataTable(
        headingRowColor: WidgetStatePropertyAll(
          theme.colorScheme.primary.withValues(alpha: .07),
        ),
        columnSpacing: 18,
        horizontalMargin: 8,
        columns: const [
          DataColumn(label: Text('Catégorie')),
          DataColumn(label: Text('A')),
          DataColumn(label: Text('B')),
          DataColumn(label: Text('Delta')),
          DataColumn(label: Text('Delta %')),
        ],
        rows: comparisons.map((row) {
          final isIncrease = row.delta > 0;
          final isDecrease = row.delta < 0;

          final color = isIncrease
              ? theme.colorScheme.error
              : isDecrease
              ? theme.colorScheme.budgetSuccess
              : Colors.grey;

          final icon = isIncrease
              ? Icons.arrow_upward
              : isDecrease
              ? Icons.arrow_downward
              : Icons.remove;

          final percentage = row.deltaPct == null
              ? '—'
              : '${row.deltaPct! > 0 ? '+' : ''}${row.deltaPct!.toStringAsFixed(1).replaceAll('.', ',')}%';

          return DataRow(
            cells: [
              DataCell(Text(row.category, style: theme.textTheme.bodySmall)),

              DataCell(Text(formatMad(row.amountA))),

              DataCell(Text(formatMad(row.amountB))),

              DataCell(
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(icon, color: color, size: 16),
                    const SizedBox(width: 4),
                    Text(
                      formatMad(row.delta.abs()),
                      style: TextStyle(
                        color: color,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),

              DataCell(
                Text(
                  percentage,
                  style: TextStyle(color: color, fontWeight: FontWeight.bold),
                ),
              ),
            ],
          );
        }).toList(),
      ),
    );
  }

  // AUTOMATIC SYNTHESIS
  Widget _buildComparisonSynthesis(List<ComparisonRow> comparisons) {
    final theme = Theme.of(context);

    final increases = comparisons.where((row) => row.delta > 0).toList()
      ..sort((a, b) => b.delta.compareTo(a.delta));

    final decreases = comparisons.where((row) => row.delta < 0).toList()
      ..sort((a, b) => a.delta.compareTo(b.delta));

    String message;
    Color color;
    IconData icon;

    if (increases.isNotEmpty) {
      final row = increases.first;

      if (row.deltaPct == null) {
        message =
            'Nouvelle dépense en ${row.category} : ${formatMad(row.amountB)}.';
      } else {
        message =
            'Vous dépensez ${row.deltaPct!.toStringAsFixed(1).replaceAll('.', ',')}% de plus en ${row.category}.';
      }

      color = theme.colorScheme.error;
      icon = Icons.trending_up;
    } else if (decreases.isNotEmpty) {
      final row = decreases.first;

      message =
          'Vous dépensez ${row.deltaPct!.abs().toStringAsFixed(1).replaceAll('.', ',')}% de moins en ${row.category}.';

      color = theme.colorScheme.budgetSuccess;
      icon = Icons.trending_down;
    } else {
      message = 'Vos dépenses sont stables entre ces deux périodes.';
      color = theme.colorScheme.onSurfaceVariant;
      icon = Icons.trending_flat;
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(kSpace16),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color),

          const SizedBox(width: kSpace8),

          Expanded(
            child: Text(
              message,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: color,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
