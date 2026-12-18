import 'package:flutter/material.dart';

import '../models/expense.dart';
import '../theme/category_style.dart';
import '../theme/app_theme.dart';

class ExpenseTile extends StatelessWidget {
  final Expense expense;
  final VoidCallback? onTap;
  final Widget? badge;
  final VoidCallback? onDetails;
  final bool pastel;

  const ExpenseTile({
    super.key,
    required this.expense,
    this.onTap,
    this.badge,
    this.onDetails,
    this.pastel = false,
  });

  String _formatDate(DateTime date) {
    final day = date.day.toString().padLeft(2, '0');
    final month = date.month.toString().padLeft(2, '0');

    return '$day/$month/${date.year}';
  }

  String _formatAmount(double amount) {
    return '${amount.toStringAsFixed(2).replaceAll('.', ',')} MAD';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final base = categoryColor(expense.category);
    final color = theme.brightness == Brightness.dark
        ? Color.lerp(base, Colors.white, .4)!
        : base;

    final stacked =
        pastel &&
        MediaQuery.sizeOf(context).width <
            MediaQuery.textScalerOf(context)
                .scale(onDetails == null ? 340 : 400);
    final amount = FittedBox(
      fit: BoxFit.scaleDown,
      alignment: stacked ? Alignment.centerLeft : Alignment.centerRight,
      child: Text(
        _formatAmount(expense.amountMad),
        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
      ),
    );
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 4),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            kSpace16,
            kSpace12,
            onDetails == null ? kSpace16 : kSpace4,
            kSpace12,
          ),
          child: Row(
            children: [
              CircleAvatar(
                backgroundColor: pastel
                    ? categoryBackgroundColor(expense.category)
                    : color.withValues(alpha: 0.15),
                child: Icon(
                  categoryIcon(expense.category),
                  color: pastel ? categoryForegroundColor : color,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                flex: 3,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      expense.description,
                      style: theme.textTheme.titleMedium,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${_formatDate(onDetails == null ? expense.date : expense.date.toLocal())} • ${expense.category}',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    if (stacked) ...[const SizedBox(height: kSpace4), amount],
                    ?badge,
                  ],
                ),
              ),
              if (!stacked) ...[
                const SizedBox(width: kSpace8),
                Expanded(flex: 2, child: amount),
              ],
              if (onDetails != null)
                IconButton(
                  tooltip: 'Détails de ${expense.description}',
                  icon: const Icon(Icons.more_horiz_rounded),
                  onPressed: onDetails,
                ),
            ],
          ),
        ),
      ),
    );
  }
}
