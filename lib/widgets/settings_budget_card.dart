import '../language.dart';
import '../providers/recurring_provider.dart';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/budget_provider.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import '../providers/expense_provider.dart';
import '../coach/provider.dart';
import '../coach/allowance.dart';
import '../services/stats_service.dart';
import 'category_limits.dart';
import 'savings_goals.dart';
import 'settings_action.dart';

Future<void> openMonthlyBudget(BuildContext context) {
  final month = monthKey(DateTime.now());
  final provider = context.read<BudgetProvider>();
  final now = DateTime.now();
  final previous = monthKey(DateTime(now.year, now.month - 1));
  return openSettingsSheet(
    context,
    _BudgetEditor(
      month: month,
      amount: provider.infoFor(month, 0).limit,
      provider: provider,
      previous: provider.infoFor(previous, 0).limit,
      expenses: context.read<ExpenseProvider?>(),
      coach: context.read<CoachProvider?>(),
    ),
  );
}

class SettingsBudgetCard extends StatelessWidget {
  const SettingsBudgetCard({super.key});
  @override
  Widget build(BuildContext context) {
    final month = monthKey(DateTime.now());
    final provider = context.watch<BudgetProvider>();
    final amount = provider.infoFor(month, 0).limit;
    return Card(
      child: Column(
        children: [
          ListTile(
            leading: const CircleAvatar(
              child: Icon(Icons.account_balance_wallet_outlined),
            ),
            title: Text(context.tr('Budget mensuel')),
            subtitle: Text(context.month(monthLabel(month))),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Text(
              amount == null
                  ? context.tr('Aucun budget défini')
                  : formatMad(amount),
              style: Theme.of(context).textTheme.titleLarge,
            ),
          ),
          TextButton(
            onPressed: () => openMonthlyBudget(context),
            child: Text(
              amount == null
                  ? context.tr('Définir le budget')
                  : context.tr('Modifier le budget'),
            ),
          ),
          if (context.read<ExpenseProvider?>() != null)
            TextButton.icon(
              icon: const Icon(Icons.pie_chart_outline),
              onPressed: () => openCategoryLimits(context, month),
              label: Text(context.tr('Plafonds par catégorie')),
            ),
          const GoalsButton(),
        ],
      ),
    );
  }
}

class _BudgetEditor extends StatefulWidget {
  const _BudgetEditor({
    required this.month,
    required this.amount,
    required this.provider,
    required this.previous,
    required this.expenses,
    required this.coach,
  });
  final String month;
  final double? amount;
  final BudgetProvider provider;
  final double? previous;
  final ExpenseProvider? expenses;
  final CoachProvider? coach;
  @override
  State<_BudgetEditor> createState() => _BudgetEditorState();
}

class _BudgetEditorState extends State<_BudgetEditor> {
  final form = GlobalKey<FormState>();
  late final String? owner;
  late final controller = TextEditingController(
    text: widget.amount?.toStringAsFixed(2).replaceAll('.', ',') ?? '',
  );
  bool closing = false;
  bool failed = false;
  late bool repeat = widget.provider.repeatMonthly;
  @override
  void initState() {
    super.initState();
    owner = widget.provider.userId;
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  bool canSave() {
    if (closing || ModalRoute.of(context)?.isCurrent != true) return false;
    if (owner != widget.provider.userId ||
        widget.month != monthKey(DateTime.now())) {
      Navigator.pop(context);
      return false;
    }
    setState(() => closing = true);
    return true;
  }

  Future<void> save({bool remove = false}) async {
    if ((!remove && !form.currentState!.validate()) || !canSave()) return;
    try {
      await widget.provider.saveMonthlyPlan(
        widget.month,
        remove
            ? null
            : double.parse(controller.text.trim().replaceAll(',', '.')),
        repeat: repeat,
      );
      if (mounted && ModalRoute.of(context)?.isCurrent == true) {
        Navigator.pop(context);
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          closing = false;
          failed = true;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => Form(
    key: form,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          context
              .tr('Budget de {month}')
              .replaceAll('{month}', context.month(monthLabel(widget.month))),
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: kSpace20),
        TextFormField(
          controller: controller,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          textInputAction: TextInputAction.done,
          onFieldSubmitted: (_) => save(),
          decoration: InputDecoration(
            labelText: context.tr('Montant'),
            hintText: '0,00',
            suffixText: 'MAD',
            errorMaxLines: 8,
          ),
          validator: (v) => validateBudgetAmount(context, v),
        ),
        if (widget.previous != null)
          TextButton.icon(
            onPressed: () => controller.text = widget.previous!
                .toStringAsFixed(2)
                .replaceAll('.', ','),
            icon: const Icon(Icons.history),
            label: Text(context.tr('Reprendre le montant du mois précédent')),
          ),
        if (widget.expenses != null)
          ListenableBuilder(
            listenable: Listenable.merge([
              controller,
              widget.expenses,
              widget.provider,
              widget.coach,
            ]),
            builder: (context, _) {
              final expenses = widget.expenses!;
              if (owner != expenses.userId ||
                  owner != widget.provider.userId ||
                  validateBudgetAmount(context, controller.text) != null) {
                return const SizedBox.shrink();
              }
              final now = DateTime.now();
              final limit = double.parse(
                controller.text.trim().replaceAll(',', '.'),
              );
              final entries = expenses.expensesOfMonth(widget.month);
              final remaining = limit - StatsService.total(entries);
              final bills = context.read<RecurringProvider?>();
              final costs = widget.coach?.settings.costs;
              final current = AllowanceCalculator.calculate(
                now: now,
                limit: limit,
                expenses: entries,
                costs: costs == null
                    ? const []
                    : bills?.otherCosts(costs) ?? costs,
                reserved: bills?.outstanding ?? 0,
                paid: widget.coach?.settings.paidFor(widget.month) ?? const {},
              );
              final today = current.leftToday.clamp(0.0, double.infinity);
              final style = Theme.of(context);
              return Padding(
                padding: const EdgeInsets.only(top: kSpace12),
                child: Container(
                  decoration: BoxDecoration(
                    color: style.colorScheme.surfaceContainerHighest,
                    borderRadius: AppRadii.field,
                  ),
                  padding: const EdgeInsets.all(kSpace12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        '${context.tr(remaining < 0 ? "Dépassement de" : "Reste")} · ${formatMad(remaining.abs())}',
                        style: style.textTheme.titleMedium,
                      ),
                      Text(
                        context
                            .tr('Aujourd’hui : ≈ {amount} MAD disponibles')
                            .replaceAll('{amount}', today.floor().toString()),
                      ),
                      Text(
                        '${context.tr("Jours restants, aujourd’hui inclus")} · ${current.daysLeft}',
                        style: style.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        const SizedBox(height: kSpace16),
        SwitchListTile.adaptive(
          key: const ValueKey('monthly-renewal'),
          contentPadding: EdgeInsets.zero,
          title: Text(context.tr('Reconduction automatique')),
          subtitle: Text(
            context.tr(
              'Reprendre le budget et les plafonds chaque mois sur cet appareil, sans remplacer les montants déjà définis.',
            ),
          ),
          value: repeat,
          onChanged: closing ? null : (value) => setState(() => repeat = value),
        ),
        if (failed)
          Text(context.tr('Impossible de terminer cette action. Réessayez.')),
        FilledButton(
          onPressed: closing ? null : save,
          child: Text(context.tr('Enregistrer')),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(context.tr('Annuler')),
        ),
        if (widget.expenses != null)
          OutlinedButton.icon(
            icon: const Icon(Icons.pie_chart_outline),
            onPressed: () => openCategoryLimits(context, widget.month),
            label: Text(context.tr('Plafonds par catégorie')),
          ),
        const GoalsButton(),
        if (widget.amount != null)
          ConfirmAction(
            label: context.tr('Supprimer le budget'),
            question: context.tr('Supprimer ce budget ?'),
            detail: [
              context
                  .tr(
                    'La limite de {month} sera supprimée. Vos dépenses et les autres mois seront conservés.',
                  )
                  .replaceAll(
                    '{month}',
                    context.month(monthLabel(widget.month)),
                  ),
              if (widget.provider.repeatMonthly)
                context.tr('La reconduction automatique sera désactivée.'),
            ].join(' '),
            action: context.tr('Supprimer'),
            onConfirm: () => save(remove: true),
          ),
      ],
    ),
  );
}
