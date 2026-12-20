import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../coach/provider.dart';
import '../coach/settings.dart';
import '../coach/settings_screen.dart';
import '../language.dart';
import '../providers/budget_provider.dart';
import '../providers/expense_provider.dart';
import '../providers/recurring_provider.dart';
import '../services/stats_service.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import '../widgets/brand.dart';
import '../widgets/category_limits.dart';
import '../widgets/financial_overview_card.dart';
import '../widgets/savings_goals.dart';
import '../widgets/settings_budget_card.dart';
import 'recurring_screen.dart';

class BudgetScreen extends StatelessWidget {
  const BudgetScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final month = monthKey(now);
    final expenses = context.watch<ExpenseProvider>();
    final budgets = context.watch<BudgetProvider>();
    final visibility = context.watch<BudgetVisibility>();
    final ready =
        expenses.loaded && budgets.loaded && expenses.userId == budgets.userId;
    final info = budgets.infoFor(
      month,
      StatsService.total(expenses.expensesOfMonth(month)),
    );
    void open(Widget screen) => Navigator.push(
      context,
      MaterialPageRoute<void>(builder: (_) => screen),
    );
    return Scaffold(
      appBar: brandBar(context, context.month(monthLabel(month))),
      body: !ready
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: pageInsets(context),
              children: [
                FinancialOverviewCard(
                  info: info,
                  today: now,
                  hidden: visibility.hidden,
                  onToggle: () => visibility.toggle(context),
                ),
                const SizedBox(height: kSpace8),
                if (visibility.hidden)
                  Text(
                    context.tr(
                      'Affichez les montants pour consulter les détails.',
                    ),
                    textAlign: TextAlign.center,
                  )
                else ...[
                  FilledButton.icon(
                    icon: const Icon(Icons.edit_outlined),
                    label: Text(
                      context.tr(
                        info.hasBudget
                            ? 'Modifier le budget'
                            : 'Définir le budget',
                      ),
                    ),
                    onPressed: () => openMonthlyBudget(context),
                  ),
                  const SizedBox(height: kSpace16),
                  Card(
                    child: Column(
                      children: [
                        ListTile(
                          leading: const Icon(Icons.pie_chart_outline),
                          title: Text(context.tr('Plafonds par catégorie')),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () => openCategoryLimits(context, month),
                        ),
                        if (context.watch<RecurringProvider?>() != null)
                          ListTile(
                            leading: const Icon(Icons.event_repeat_rounded),
                            title: Text(context.tr('Dépenses récurrentes')),
                            subtitle: Text(context.tr('Rappels de paiement')),
                            trailing: const Icon(Icons.chevron_right),
                            onTap: () => open(const RecurringScreen()),
                          ),
                        if (context.watch<CoachProvider?>() != null &&
                            context.watch<CoachSettingsProvider?>() != null)
                          ListTile(
                            leading: const Icon(Icons.notifications_outlined),
                            title: Text(context.tr('Charges fixes')),
                            subtitle: Text(context.tr('Alertes du Coach')),
                            trailing: const Icon(Icons.chevron_right),
                            onTap: () => open(const CoachSettingsScreen()),
                          ),
                        const GoalsButton(asTile: true),
                      ],
                    ),
                  ),
                  CategoryAlerts(month: month),
                ],
              ],
            ),
    );
  }
}
