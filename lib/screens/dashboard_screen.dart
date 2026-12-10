import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../theme/category_style.dart';
import '../utils/formatters.dart';
import '../widgets/summary_card.dart';
import '../widgets/section_header.dart';

/// Displays the monthly financial dashboard.
/// Uses static demonstration data for the initial UI.
class DashboardScreen extends StatelessWidget {
  const DashboardScreen({super.key});

  // Static financial data.
  static const double budget = 1800.0;
  static const double spent = 1250.0;
  static const double remaining = budget - spent;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Tableau de bord')),

      body: ListView(
        padding: const EdgeInsets.all(kSpace16),

        children: [
          // 1. Monthly summary.
          const SectionHeader('Résumé mensuel'),

          SummaryCard(
            title: 'Budget mensuel',
            value: formatMad(budget),
            icon: Icons.account_balance_wallet,
            color: AppTheme.primaryColor,
          ),

          const SizedBox(height: kSpace8),

          SummaryCard(
            title: 'Total dépensé',
            value: formatMad(spent),
            icon: Icons.receipt_long,
            color: AppTheme.secondaryColor,
          ),

          const SizedBox(height: kSpace8),

          SummaryCard(
            title: 'Budget restant',
            value: formatMad(remaining),
            icon: Icons.savings,
            color: AppTheme.successColor,
          ),

          const SizedBox(height: kSpace16),

          // 2. Top expense categories.
          const SectionHeader('Catégories principales'),

          Card(
            child: Padding(
              padding: const EdgeInsets.all(kSpace16),

              child: Column(
                children: [
                  _buildCategoryRow('Alimentation', 500.0),

                  const SizedBox(height: kSpace16),

                  _buildCategoryRow('Transport', 350.0),

                  const SizedBox(height: kSpace16),

                  _buildCategoryRow('Études', 250.0),
                ],
              ),
            ),
          ),

          const SizedBox(height: kSpace16),

          // 3. Recent expenses.
          const SectionHeader('Dernières dépenses'),

          Card(
            child: Column(
              children: [
                _buildExpenseTile('Taxi', 'Transport', 25.0),

                const Divider(height: 1),

                _buildExpenseTile('Déjeuner', 'Alimentation', 45.0),

                const Divider(height: 1),

                _buildExpenseTile('Impression du cours', 'Études', 15.0),
              ],
            ),
          ),

          // Bottom space to avoid overlap with the FAB.
          const SizedBox(height: 96),
        ],
      ),
    );
  }

  // Builds a category row with its amount and progress bar.
  Widget _buildCategoryRow(String category, double amount) {
    final color = categoryColor(category);

    final double ratio = spent > 0
        ? (amount / spent).clamp(0.0, 1.0).toDouble()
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
