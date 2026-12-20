import '../language.dart';
import 'brand.dart';

import 'package:shared_preferences/shared_preferences.dart';

import 'package:flutter/material.dart';

import 'package:provider/provider.dart';

import '../coach/allowance.dart';
import '../coach/provider.dart';
import '../providers/expense_provider.dart';
import '../providers/budget_provider.dart';
import '../providers/recurring_provider.dart';
import '../services/budget_calc.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import 'budget_progress_card.dart';

class BudgetVisibility extends ChangeNotifier {
  BudgetVisibility(this.owner) : hidden = owner != null {
    if (owner != null) _restore();
  }
  final String? owner;
  bool hidden;
  bool _disposed = false;
  int _revision = 0;
  String get _key => 'hideAmounts:$owner';

  Future<void> _restore() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (_disposed || _revision != 0) return;
      hidden = prefs.getBool(_key) ?? false;
      notifyListeners();
    } catch (_) {
      // Keep amounts hidden if the saved preference cannot be read.
    }
  }

  Future<void> toggle(BuildContext context) async {
    final revision = ++_revision;
    final value = hidden = !hidden;
    notifyListeners();
    if (owner == null) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      if (revision != _revision || await prefs.setBool(_key, value)) return;
    } catch (_) {
      // Keep this session's choice even if storage is unavailable.
    }
    if (!_disposed && revision == _revision && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            context.tr('Impossible de mémoriser le choix de confidentialité.'),
          ),
        ),
      );
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

class HiddenAmountsScreen extends StatelessWidget {
  const HiddenAmountsScreen(this.title, {super.key});
  final String title;
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: brandBar(context, title),
    body: SafeArea(
      child: Center(
        child: SingleChildScrollView(
          padding: pageInsets(context),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.visibility_off_outlined, size: 42),
              const SizedBox(height: kSpace16),
              Text(
                context.tr('Les montants sont masqués'),
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: kSpace16),
              FilledButton.icon(
                onPressed: () =>
                    context.read<BudgetVisibility>().toggle(context),
                icon: const Icon(Icons.visibility_outlined),
                label: Text(context.tr('Afficher les montants')),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class FinancialOverviewCard extends StatelessWidget {
  const FinancialOverviewCard({
    super.key,
    required this.info,
    this.today,
    this.simple = false,
    required this.hidden,
    required this.onToggle,
  });
  final BudgetInfo info;
  final DateTime? today;
  final bool simple;
  final bool hidden;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final now = today;
    final expenses = context.watch<ExpenseProvider?>();
    final budgets = context.watch<BudgetProvider?>();
    final coach = context.watch<CoachProvider?>();
    final bills = context.watch<RecurringProvider?>();
    final settings = coach?.settings;
    final allowance =
        !hidden &&
            now != null &&
            info.hasBudget &&
            expenses != null &&
            expenses.loaded &&
            budgets != null &&
            budgets.loaded &&
            expenses.userId == budgets.userId &&
            (bills == null || expenses.userId == null || bills.ready) &&
            (coach == null || coach.sameProfile)
        ? AllowanceCalculator.calculate(
            now: now,
            limit: info.limit,
            expenses: expenses.expensesOfMonth(monthKey(now)),
            reserved: bills?.outstanding ?? 0,
            costs: settings == null
                ? const []
                : bills?.otherCosts(settings.costs) ?? settings.costs,
            paid: settings?.paidFor(monthKey(now)) ?? const {},
          )
        : null;
    final colors = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    Widget amount(double? value, TextStyle? style) {
      if (value == null) return Text(context.tr('Non défini'), style: style);
      if (hidden) {
        return Text(
          '••••',
          semanticsLabel: context.tr('Montant masqué'),
          style: style,
        );
      }
      return Reveal(
        key: ValueKey(value),
        distance: 4,
        child: FittedBox(
          alignment: Alignment.centerLeft,
          fit: BoxFit.scaleDown,
          child: Text(formatMad(value), style: style),
        ),
      );
    }

    Widget metric(String label, double? value) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: text.bodySmall),
        const SizedBox(height: kSpace4),
        amount(value, text.titleMedium),
      ],
    );

    final reserved = allowance?.fixedRemaining ?? 0;
    final net =
        ((info.remaining ?? 0) * 100).round() - (reserved * 100).round();
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          kSpace20,
          kSpace12,
          kSpace16,
          kSpace20,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  decoration: const BoxDecoration(
                    color: AppColors.lime,
                    shape: BoxShape.circle,
                  ),
                  padding: const EdgeInsets.all(kSpace8),
                  child: const Icon(
                    Icons.account_balance_wallet_outlined,
                    size: 20,
                    color: AppColors.ink,
                  ),
                ),
                const SizedBox(width: kSpace12),
                Expanded(
                  child: Text(
                    context.tr(
                      reserved > 0
                          ? 'Disponible après charges'
                          : info.hasBudget
                          ? 'Budget restant'
                          : 'Total dépensé',
                    ),
                    style: text.titleMedium,
                  ),
                ),
                IconButton(
                  tooltip: hidden
                      ? context.tr('Afficher les montants')
                      : context.tr('Masquer les montants'),
                  onPressed: onToggle,
                  icon: Icon(
                    hidden
                        ? Icons.visibility_off_outlined
                        : Icons.visibility_outlined,
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ],
            ),
            const SizedBox(height: kSpace4),
            amount(
              info.hasBudget ? net / 100 : info.spent,
              info.hasBudget
                  ? text.displaySmall?.copyWith(
                      color: net < 0 ? colors.error : colors.onSurface,
                    )
                  : text.headlineSmall,
            ),
            if (!simple && !hidden) ...[
              const SizedBox(height: kSpace12),
              BudgetProgressCard(budgetInfo: info, showAmounts: false),
            ],
            if (!simple && info.hasBudget) ...[
              const SizedBox(height: kSpace12),
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                spacing: kSpace12,
                runSpacing: kSpace12,
                children: [
                  metric(context.tr('Total dépensé'), info.spent),
                  metric(context.tr('Budget mensuel'), info.limit),
                ],
              ),
            ],
            if (allowance != null) ...[
              if (allowance.fixedRemaining > 0) ...[
                const Divider(height: kSpace24),
                for (final (label, value) in [
                  ('Charges à payer', allowance.fixedRemaining),
                  ('Budget restant', info.remaining!),
                ])
                  Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    spacing: kSpace8,
                    children: [
                      Text(context.tr(label)),
                      amount(
                        value,
                        text.titleSmall?.copyWith(
                          color: value < 0 ? colors.error : null,
                        ),
                      ),
                    ],
                  ),
              ],
              if (allowance.remaining > 0 &&
                  (info.spent -
                              allowance.spentBeforeToday -
                              allowance.spentToday)
                          .abs() <
                      .005) ...[
                const Divider(height: kSpace24),
                Row(
                  children: [
                    Icon(Icons.today_outlined, color: colors.primary, size: 20),
                    const SizedBox(width: kSpace8),
                    Expanded(
                      child: Text(
                        dailyText(allowance, translate: context.tr),
                        style: text.titleSmall,
                      ),
                    ),
                    IconButton(
                      tooltip: context.tr('Calcul du budget quotidien'),
                      icon: const Icon(Icons.info_outline, size: 20),
                      onPressed: () => showDialog<void>(
                        context: context,
                        builder: (context) => AlertDialog(
                          scrollable: true,
                          title: Text(context.tr('Calcul du budget quotidien')),
                          content: Text(
                            fillMessage(
                              context.tr(
                                'Après les charges à payer, le solde de ce matin ({0}) est réparti sur les {1} jours restants, aujourd’hui compris. Les dépenses du jour ({2}) sont ensuite déduites de la part du jour ({3}).',
                              ),
                              [
                                formatMad(allowance.available),
                                allowance.daysLeft,
                                formatMad(allowance.spentToday),
                                formatMad(allowance.dailyAllowance),
                              ],
                            ),
                          ),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.pop(context),
                              child: Text(context.tr('Fermer')),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }
}
