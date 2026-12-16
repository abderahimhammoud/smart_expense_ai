
import 'package:flutter/material.dart';

import '../models/expense.dart';

class ExpenseTile extends StatelessWidget {
  final Expense expense;
  final VoidCallback? onTap;

  const ExpenseTile({
    super.key,
    required this.expense,
    this.onTap,
  });

  IconData _getCategoryIcon(String category) {
    switch (category.toLowerCase()) {
      case 'alimentation':
        return Icons.restaurant;

      case 'transport':
        return Icons.directions_bus;

      case 'logement':
        return Icons.home;

      case 'études':
      case 'etudes':
        return Icons.school;

      case 'communication':
        return Icons.phone_android;

      case 'santé':
      case 'sante':
        return Icons.local_hospital;

      case 'loisirs':
        return Icons.sports_esports;

      default:
        return Icons.category;
    }
  }

  Color _getCategoryColor(String category) {
    switch (category.toLowerCase()) {
      case 'alimentation':
        return Colors.orange;

      case 'transport':
        return Colors.blue;

      case 'logement':
        return Colors.brown;

      case 'études':
      case 'etudes':
        return Colors.purple;

      case 'communication':
        return Colors.teal;

      case 'santé':
      case 'sante':
        return Colors.red;

      case 'loisirs':
        return Colors.pink;

      default:
        return Colors.grey;
    }
  }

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
    final color = _getCategoryColor(expense.category);

    return Card(
      margin: const EdgeInsets.symmetric(
        horizontal: 12,
        vertical: 5,
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            children: [
              CircleAvatar(
                backgroundColor: color.withValues(alpha: 0.15),
                child: Icon(
                  _getCategoryIcon(expense.category),
                  color: color,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                flex: 3,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      expense.description,
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${_formatDate(expense.date)} • ${expense.category}',
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                flex: 2,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerRight,
                  child: Text(
                    _formatAmount(expense.amountMad),
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
