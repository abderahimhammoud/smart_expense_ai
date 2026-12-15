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
    // La couleur et l'icône dépendent de la catégorie de cette dépense.
    final color = categoryColor(expense.category);

    final compact =
        MediaQuery.sizeOf(context).width < 480 ||
        MediaQuery.textScalerOf(context).scale(14) > 18;
    final amount = Text(
      formatMad(expense.amountMad),
      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
    );

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      child: ListTile(
        onTap: onTap,
        leading: CircleAvatar(
          // Utilise une version pâle de la couleur pour le fond de l'icône.
          backgroundColor: color.withValues(alpha: 0.15),
          child: Icon(categoryIcon(expense.category), color: color),
        ),
        title: Text(
          expense.description,
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('${formatDate(expense.date)} • ${expense.category}'),
            if (compact) amount,
          ],
        ),
        trailing: compact ? null : amount,
      ),
    );
  }
}
