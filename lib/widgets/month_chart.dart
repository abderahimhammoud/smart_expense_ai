import 'package:flutter/material.dart';

import '../models/expense.dart';
import '../utils/formatters.dart';

class MonthChart extends StatefulWidget {
  const MonthChart({super.key, required this.expenses});
  final List<Expense> expenses;

  @override
  State<MonthChart> createState() => _MonthChartState();
}

class _MonthChartState extends State<MonthChart> {
  int? selected;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final date = widget.expenses.first.date;
    final days = DateUtils.getDaysInMonth(date.year, date.month);
    final totals = List.filled((days / 7).ceil(), 0.0);
    for (final expense in widget.expenses) {
      totals[(expense.date.day - 1) ~/ 7] += expense.amountMad;
    }
    final peak = totals.reduce((a, b) => a > b ? a : b);
    final active = selected ?? totals.indexOf(peak);
    String range(int i) => i * 7 + 1 == days
        ? '$days'
        : '${i * 7 + 1}–${(i * 7 + 7).clamp(1, days)}';
    String period(int i) =>
        i * 7 + 1 == days ? 'Jour $days' : 'Jours ${range(i)}';
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Dépenses par semaine', style: theme.textTheme.titleMedium),
            const SizedBox(height: 6),
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              spacing: 8,
              children: [
                Text(
                  period(active),
                  style: TextStyle(color: colors.onSurfaceVariant),
                ),
                Text(
                  formatMad(totals[active]),
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: colors.primary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                for (int i = 0; i < totals.length; i++)
                  Expanded(
                    child: Semantics(
                      button: true,
                      selected: i == active,
                      label: '${period(i)}, ${formatMad(totals[i])}',
                      child: InkWell(
                        onTap: () => setState(() => selected = i),
                        child: Column(
                          children: [
                            Container(
                              height: 88,
                              width: 26,
                              alignment: Alignment.bottomCenter,
                              decoration: BoxDecoration(
                                color: colors.primary.withValues(alpha: .06),
                                borderRadius: BorderRadius.circular(7),
                              ),
                              child: AnimatedContainer(
                                duration:
                                    MediaQuery.disableAnimationsOf(context)
                                    ? Duration.zero
                                    : const Duration(milliseconds: 200),
                                height: peak > 0 ? 88 * totals[i] / peak : 0,
                                decoration: BoxDecoration(
                                  color: i == active
                                      ? colors.primary
                                      : colors.primary.withValues(alpha: .4),
                                  borderRadius: BorderRadius.circular(7),
                                ),
                              ),
                            ),
                            const SizedBox(height: 8),
                            ExcludeSemantics(
                              child: Text(
                                range(i),
                                textAlign: TextAlign.center,
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: i == active
                                      ? colors.primary
                                      : colors.onSurfaceVariant,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
