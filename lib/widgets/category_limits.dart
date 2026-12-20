import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../language.dart';
import '../models/app_category.dart';
import '../providers/budget_provider.dart';
import '../providers/expense_provider.dart';
import '../services/budget_calc.dart';
import '../services/stats_service.dart';
import '../theme/app_theme.dart';
import '../theme/category_style.dart';
import '../utils/formatters.dart';
import '../utils/validators.dart';
import 'settings_action.dart';

String? validateBudgetAmount(BuildContext context, String? raw) {
  final error = Validators.validateAmount(raw);
  if (error != null) return context.tr(error).replaceAll(' DH', ' MAD');
  if (!RegExp(r'^\d+([.,]\d{1,2})?$').hasMatch(raw!.trim())) {
    return context.tr('Deux décimales maximum.');
  }
  return null;
}

Future<void> openCategoryLimit(
  BuildContext context,
  String month,
  String category, {
  double? suggestion,
}) {
  final budgets = context.read<BudgetProvider>();
  return openSettingsSheet(
    context,
    _LimitEditor(
      provider: budgets,
      owner: budgets.userId,
      month: month,
      category: category,
      initial: budgets.categoryLimits(month)[category],
      suggestion: suggestion,
    ),
  );
}

Future<void> openCategoryLimits(BuildContext context, String month) {
  final budgets = context.read<BudgetProvider>();
  final expenses = context.read<ExpenseProvider>();
  final user = budgets.userId;
  return openSettingsSheet(
    context,
    ListenableBuilder(
      listenable: Listenable.merge([budgets, expenses]),
      builder: (context, _) {
        if (budgets.userId != user || expenses.userId != user) {
          return Text(context.tr('Session terminée'));
        }
        final totals = StatsService.totalsByCategory(
          expenses.expensesOfMonth(month),
        );
        final limits = budgets.categoryLimits(month);
        final monthly = budgets.infoFor(month, 0).limit;
        final extra =
            limits.values.fold<double>(0, (a, b) => a + b) - (monthly ?? 0);
        final categories = {
          ...limits.keys,
          ...totals.keys,
          ...AppCategory.names,
        };
        final text = Theme.of(context).textTheme;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    context.tr('Plafonds par catégorie'),
                    style: text.titleLarge,
                  ),
                ),
                IconButton(
                  tooltip: context.tr('Fermer'),
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
            Text(context.month(monthLabel(month)), style: text.titleMedium),
            const SizedBox(height: kSpace8),
            Text(
              context.tr(
                'Les plafonds sont indépendants du budget mensuel et restent sur cet appareil.',
              ),
              style: text.bodySmall,
            ),
            if (monthly != null && extra >= .005)
              Text(
                fillMessage(
                  context.tr(
                    'Les plafonds dépassent le budget mensuel de {0}.',
                  ),
                  [formatMad(extra)],
                ),
                style: text.bodyMedium?.copyWith(
                  color: Theme.of(context).colorScheme.budgetWarning,
                ),
              ),
            const SizedBox(height: kSpace12),
            for (final name in categories)
              _LimitRow(
                name: name,
                info: BudgetCalc.calculate(
                  limit: limits[name],
                  spent: totals[name] ?? 0,
                ),
                onTap: () => openCategoryLimit(context, month, name),
              ),
          ],
        );
      },
    ),
  );
}

class CategoryAlerts extends StatelessWidget {
  const CategoryAlerts({super.key, required this.month});
  final String month;
  @override
  Widget build(BuildContext context) {
    final budgets = context.watch<BudgetProvider>();
    final limits = budgets.categoryLimits(month);
    final expenses = context.watch<ExpenseProvider>();
    if (limits.isEmpty || budgets.userId != expenses.userId) {
      return const SizedBox.shrink();
    }
    final totals = StatsService.totalsByCategory(
      expenses.expensesOfMonth(month),
    );
    final warnings = [
      for (final e in limits.entries)
        (
          name: e.key,
          info: BudgetCalc.calculate(limit: e.value, spent: totals[e.key] ?? 0),
        ),
    ]..sort((a, b) => b.info.ratio!.compareTo(a.info.ratio!));
    final first = warnings.first;
    if (first.info.alert == BudgetAlert.none) return const SizedBox.shrink();
    return Semantics(
      liveRegion: true,
      child: Card(
        child: _LimitRow(
          name: first.name,
          info: first.info,
          onTap: () => openCategoryLimits(context, month),
        ),
      ),
    );
  }
}

class _LimitRow extends StatelessWidget {
  const _LimitRow({
    required this.name,
    required this.info,
    required this.onTap,
  });
  final String name;
  final BudgetInfo info;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final status = info.alert;
    final color = switch (status) {
      BudgetAlert.none => colors.budgetSuccess,
      BudgetAlert.warning || BudgetAlert.nearLimit => colors.budgetWarning,
      _ => colors.error,
    };
    final ratio = info.ratio;
    final percent = NumberFormat('0.##', 'fr').format((ratio ?? 0) * 100);
    final label = switch (status) {
      BudgetAlert.exceeded =>
        '${context.tr("Plafond dépassé")} · ${formatMad(-info.remaining!)}',
      BudgetAlert.reached => context.tr('Plafond atteint'),
      BudgetAlert.nearLimit =>
        '${context.tr("Plafond presque atteint")} · $percent %',
      BudgetAlert.warning => fillMessage(
        context.tr('Attention · {0} % du plafond utilisé'),
        [percent],
      ),
      _ => fillMessage(context.tr('Plafond utilisé à {0} %'), [percent]),
    };
    return InkWell(
      onTap: onTap,
      borderRadius: AppRadii.field,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          vertical: kSpace12,
          horizontal: kSpace8,
        ),
        child: Row(
          children: [
            CircleAvatar(
              backgroundColor: categoryBackgroundColor(name),
              child: Icon(categoryIcon(name), color: categoryForegroundColor),
            ),
            const SizedBox(width: kSpace12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(context.tr(name), style: theme.textTheme.titleMedium),
                  Text(
                    [
                      formatMad(info.spent),
                      if (info.hasBudget) formatMad(info.limit!),
                    ].join(' / '),
                    style: theme.textTheme.bodySmall,
                  ),
                  if (ratio != null) ...[
                    const SizedBox(height: kSpace8),
                    LinearProgressIndicator(
                      value: ratio.clamp(0, 1),
                      color: color,
                      backgroundColor: colors.surfaceContainerHighest,
                      minHeight: 6,
                      borderRadius: AppRadii.small,
                    ),
                    const SizedBox(height: kSpace4),
                    Text(
                      label,
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: color,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: kSpace8),
            Icon(
              info.hasBudget ? Icons.edit_outlined : Icons.add_circle_outline,
              semanticLabel: context.tr(
                info.hasBudget ? 'Modifier le plafond' : 'Définir un plafond',
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LimitEditor extends StatefulWidget {
  const _LimitEditor({
    required this.provider,
    required this.owner,
    required this.month,
    required this.category,
    required this.initial,
    this.suggestion,
  });
  final BudgetProvider provider;
  final String? owner;
  final String month, category;
  final double? initial, suggestion;
  @override
  State<_LimitEditor> createState() => _LimitEditorState();
}

class _LimitEditorState extends State<_LimitEditor> {
  final form = GlobalKey<FormState>();
  late final amount = TextEditingController(
    text:
        (widget.initial ?? widget.suggestion)
            ?.toStringAsFixed(2)
            .replaceAll('.', ',') ??
        '',
  );
  bool busy = false, failed = false;
  @override
  void dispose() {
    amount.dispose();
    super.dispose();
  }

  Future<void> save({bool remove = false}) async {
    if (busy || ModalRoute.of(context)?.isCurrent != true) return;
    if (widget.owner != widget.provider.userId) {
      Navigator.pop(context);
      return;
    }
    if (!remove && !form.currentState!.validate()) return;
    setState(() => busy = true);
    try {
      await widget.provider.setCategoryLimit(
        widget.month,
        widget.category,
        remove ? null : double.parse(amount.text.trim().replaceAll(',', '.')),
      );
      if (mounted) Navigator.pop(context);
    } catch (_) {
      if (mounted) {
        setState(() {
          busy = false;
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
          context.tr(widget.category),
          style: Theme.of(context).textTheme.titleLarge,
        ),
        Text(context.month(monthLabel(widget.month))),
        const SizedBox(height: kSpace16),
        TextFormField(
          autofocus: true,
          controller: amount,
          enabled: !busy,
          decoration: InputDecoration(
            labelText: context.tr('Montant'),
            suffixText: 'MAD',
            errorMaxLines: 6,
          ),
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          validator: (raw) => validateBudgetAmount(context, raw),
          onFieldSubmitted: (_) => save(),
        ),
        if (failed)
          Text(context.tr('Impossible de terminer cette action. Réessayez.')),
        const SizedBox(height: kSpace12),
        FilledButton(
          onPressed: busy ? null : save,
          child: Text(context.tr('Enregistrer')),
        ),
        TextButton(
          onPressed: busy ? null : () => Navigator.pop(context),
          child: Text(context.tr('Annuler')),
        ),
        if (widget.initial != null && !busy)
          ConfirmAction(
            label: context.tr('Supprimer le plafond'),
            question: context.tr('Supprimer ce plafond ?'),
            detail: context.tr('Vos dépenses seront conservées.'),
            action: context.tr('Supprimer'),
            onConfirm: () => save(remove: true),
          ),
      ],
    ),
  );
}
