import 'package:flutter/material.dart';

import '../models/expense.dart';
import '../theme/category_style.dart';
import '../utils/formatters.dart';

class ExpenseTile extends StatelessWidget {
  final Expense expense;
  final VoidCallback? onTap;

  const ExpenseTile({super.key, required this.expense, this.onTap});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final base = categoryColor(expense.category);
    final color = theme.brightness == Brightness.dark
        ? Color.lerp(base, Colors.white, .45)!
        : base;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final amount = formatMad(expense.amountMad);
              final stacked =
                  constraints.maxWidth <
                  MediaQuery.textScalerOf(context)
                      .scale(175 + amount.length * 9.0);
              final price = Text(
                amount,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontSize: 15,
                  color: theme.colorScheme.primary,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              );
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      DecoratedBox(
                        decoration: BoxDecoration(
                          color: color.withValues(alpha: .12),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(10),
                          child: Icon(
                            categoryIcon(expense.category),
                            color: color,
                            size: 22,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              expense.description,
                              style: theme.textTheme.titleMedium,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${formatDate(expense.date)} • ${expense.category}',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (!stacked) ...[const SizedBox(width: 8), price],
                    ],
                  ),
                  if (stacked) ...[
                    const SizedBox(height: 10),
                    Align(alignment: Alignment.centerRight, child: price),
                  ],
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}
