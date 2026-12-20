import '../language.dart';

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
  final bool hideAmount;
  final bool groupedByDay;

  const ExpenseTile({
    super.key,
    required this.expense,
    this.onTap,
    this.badge,
    this.onDetails,
    this.pastel = false,
    this.hideAmount = false,
    this.groupedByDay = false,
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
    final color = theme.brightness == Brightness.dark
        ? categoryBackgroundColor(expense.category)
        : categoryColor(expense.category);

    final categoryOnly = expense.description == expense.category;
    final title = categoryOnly
        ? context.tr(expense.category)
        : expense.description;
    final date = _formatDate(
      onDetails == null ? expense.date : expense.date.toLocal(),
    );
    final stacked =
        pastel &&
        MediaQuery.sizeOf(context).width <
            MediaQuery.textScalerOf(context).scale(
              onDetails == null
                  ? 340
                  : expense.amountMad >= 10000
                  ? 420
                  : 380,
            );
    final amount = Text(
      hideAmount ? '••••' : _formatAmount(expense.amountMad),
      semanticsLabel: hideAmount ? context.tr('Montant masqué') : null,
      textAlign: stacked ? TextAlign.start : TextAlign.end,
      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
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
                    Text(title, style: theme.textTheme.titleMedium),
                    if (!groupedByDay || !categoryOnly) ...[
                      const SizedBox(height: 2),
                      Text(
                        groupedByDay
                            ? context.tr(expense.category)
                            : categoryOnly
                            ? date
                            : '$date • ${context.tr(expense.category)}',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                    if (stacked) ...[const SizedBox(height: kSpace4), amount],
                    ?badge,
                  ],
                ),
              ),
              if (!stacked) ...[
                const SizedBox(width: kSpace8),
                Expanded(flex: onDetails == null ? 2 : 3, child: amount),
              ],
              if (onDetails != null)
                IconButton(
                  tooltip: fillMessage(context.tr('Détails de {0}'), [title]),
                  icon: const Icon(Icons.chevron_right_rounded),
                  onPressed: onDetails,
                ),
            ],
          ),
        ),
      ),
    );
  }
}
