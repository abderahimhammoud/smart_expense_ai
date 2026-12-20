import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../language.dart';
import '../providers/budget_provider.dart';
import '../providers/expense_provider.dart';
import '../services/monthly_insights.dart';
import '../widgets/category_chip.dart';
import '../utils/formatters.dart';
import '../widgets/brand.dart';
import '../widgets/category_limits.dart';
import '../widgets/settings_action.dart';
import 'expenses_screen.dart';

String _summary(BuildContext context, CategoryInsight item) {
  final delta = item.delta;
  final category = context.tr(item.category);
  if (item.atRisk) {
    return fillMessage(context.tr('{0} · {1} sur un plafond de {2}'), [
      category,
      formatMad(item.current.total),
      formatMad(item.limit!),
    ]);
  }
  if (delta == null) return '$category · ${formatMad(item.current.total)}';
  if (delta == 0) return '$category · ${context.tr("Au niveau habituel")}';
  return fillMessage(
    context.tr(
      delta > 0
          ? '{0} · {1} au-dessus de la médiane'
          : '{0} · {1} sous la médiane',
    ),
    [category, formatMad(delta.abs())],
  );
}

class InsightLink extends StatelessWidget {
  const InsightLink({super.key, required this.insights});
  final MonthlyInsights insights;
  @override
  Widget build(BuildContext context) {
    final first = insights.categories.firstOrNull;
    if (first == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Card(
        child: SettingsAction(
          icon: Icons.insights_rounded,
          title: context.tr('Mes habitudes'),
          detail: _summary(context, first),
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute<void>(
              builder: (_) => InsightsScreen(
                month: first.current.month,
                owner: context.read<ExpenseProvider>().userId,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class InsightsScreen extends StatefulWidget {
  const InsightsScreen({super.key, required this.month, required this.owner});
  final DateTime month;
  final String? owner;
  @override
  State<InsightsScreen> createState() => _InsightsScreenState();
}

class _InsightsScreenState extends State<InsightsScreen> {
  String? selected;
  @override
  Widget build(BuildContext context) {
    final expenses = context.watch<ExpenseProvider>();
    final budgets = context.watch<BudgetProvider?>();
    final key = monthKey(widget.month);
    final valid = expenses.userId == widget.owner && expenses.loaded;
    final canEdit =
        budgets != null &&
        budgets.userId == widget.owner &&
        budgets.loaded &&
        key == monthKey(DateTime.now());
    final insights = MonthlyInsights(
      valid ? expenses.all : const [],
      widget.month,
      DateTime.now(),
      budgets?.userId == widget.owner
          ? budgets?.categoryLimits(key) ?? const {}
          : const {},
    );
    final item =
        insights.categories.where((e) => e.category == selected).firstOrNull ??
        insights.categories.firstOrNull;
    final theme = Theme.of(context);
    final text = theme.textTheme;
    return Scaffold(
      appBar: brandBar(context, context.tr('Mes habitudes')),
      body: SafeArea(
        child: item == null
            ? Center(
                child: Text(
                  context.tr(
                    valid
                        ? 'Aucune dépense pour cette période.'
                        : 'Session terminée',
                  ),
                ),
              )
            : SingleChildScrollView(
                padding: pageInsets(context),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      context.month(monthLabel(key)),
                      style: text.titleLarge,
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        for (final choice in insights.categories)
                          CategoryChip(
                            name: choice.category,
                            selected: choice == item,
                            onTap: () =>
                                setState(() => selected = choice.category),
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              _summary(context, item),
                              style: text.titleMedium,
                            ),
                            const SizedBox(height: 6),
                            Text(
                              context
                                  .tr(
                                    insights.partial
                                        ? 'Même période de chaque mois, jusqu’au {0} inclus.'
                                        : 'Totaux des mois complets.',
                                  )
                                  .replaceAll(
                                    '{0}',
                                    insights.end.day.toString(),
                                  ),
                              style: text.bodySmall,
                            ),
                            for (final sample in item.samples) ...[
                              const SizedBox(height: 12),
                              Wrap(
                                alignment: WrapAlignment.spaceBetween,
                                spacing: 8,
                                children: [
                                  Text(
                                    context.month(
                                      monthLabel(monthKey(sample.month)),
                                    ),
                                    style: text.labelLarge,
                                  ),
                                  Text(
                                    sample.count == 0
                                        ? '—'
                                        : formatMad(sample.total),
                                    style: text.labelLarge,
                                  ),
                                ],
                              ),
                              const SizedBox(height: 5),
                              ExcludeSemantics(
                                child: LinearProgressIndicator(
                                  minHeight: 9,
                                  borderRadius: BorderRadius.circular(8),
                                  value:
                                      sample.cents /
                                      item.samples.fold<int>(
                                        1,
                                        (max, s) =>
                                            s.cents > max ? s.cents : max,
                                      ),
                                  color: sample == item.current
                                      ? theme.colorScheme.primary
                                      : theme.colorScheme.outline,
                                  backgroundColor:
                                      theme.colorScheme.surfaceContainerHighest,
                                ),
                              ),
                            ],
                            const SizedBox(height: 14),
                            Text(
                              item.baseline == null
                                  ? context.tr(
                                      'La comparaison demande au moins deux mois avec des dépenses dans cette catégorie.',
                                    )
                                  : fillMessage(
                                      context.tr(
                                        'Médiane des {0} mois renseignés sur les trois précédents · {1}',
                                      ),
                                      [
                                        item.history.length,
                                        formatMad(item.baseline!),
                                      ],
                                    ),
                              style: text.bodySmall,
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Card(
                      color: theme.colorScheme.primaryContainer,
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: DefaultTextStyle(
                          style: text.bodyMedium!.copyWith(
                            color: theme.colorScheme.onPrimaryContainer,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Text(
                                context.tr('Votre rythme'),
                                style: text.titleMedium?.copyWith(
                                  color: theme.colorScheme.onPrimaryContainer,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                fillMessage(
                                  context.tr('Achats · {0}   Moyenne · {1}'),
                                  [
                                    item.current.count,
                                    formatMad(item.current.average),
                                  ],
                                ),
                              ),
                              if (item.baseline != null) ...[
                                const SizedBox(height: 6),
                                Text(
                                  fillMessage(
                                    context.tr(
                                      item.typicalCount == 1
                                          ? 'Médianes précédentes · 1 achat à {1}'
                                          : 'Médianes précédentes · {0} achats et {1} par achat',
                                    ),
                                    [
                                      item.typicalCount.toString().replaceFirst(
                                        RegExp(r'\.0$'),
                                        '',
                                      ),
                                      formatMad(item.typicalAverage),
                                    ],
                                  ),
                                ),
                                if (item.delta! > 0 &&
                                    (item.moreOften || item.moreExpensive))
                                  Padding(
                                    padding: const EdgeInsets.only(top: 8),
                                    child: Text(
                                      context.tr(
                                        item.moreOften && item.moreExpensive
                                            ? 'Les achats sont plus fréquents et plus chers en moyenne.'
                                            : item.moreOften
                                            ? 'Les achats sont plus fréquents.'
                                            : 'Le coût moyen par achat a augmenté.',
                                      ),
                                    ),
                                  ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    if (item.allowance != null) ...[
                      Text(
                        item.limit == null
                            ? fillMessage(
                                context.tr(
                                  'Repère mensuel basé sur la médiane des mois complets · {0}',
                                ),
                                [formatMad(item.suggestedLimit!)],
                              )
                            : fillMessage(context.tr('Plafond actuel · {0}'), [
                                formatMad(item.limit!),
                              ]),
                        style: text.titleMedium,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        item.current.total >=
                                (item.limit ?? item.suggestedLimit!)
                            ? context.tr(
                                'Plafond atteint. Vérifiez les dépenses de cette catégorie.',
                              )
                            : fillMessage(
                                context.tr(
                                  'Pour rester dans cette limite, comptez {0} par jour sur les {1} jours restants, aujourd’hui inclus.',
                                ),
                                [formatMad(item.allowance!), item.daysLeft],
                              ),
                      ),
                    ] else if (item.delta != null && item.delta! > 0)
                      Text(
                        context.tr(
                          'Examinez les achats de ce mois pour identifier les dépenses exceptionnelles.',
                        ),
                      ),
                    const SizedBox(height: 12),
                    if (canEdit)
                      FilledButton.icon(
                        onPressed: () {
                          setState(() => selected = item.category);
                          openCategoryLimit(
                            context,
                            key,
                            item.category,
                            suggestion: item.suggestedLimit,
                          );
                        },
                        icon: const Icon(Icons.tune_rounded),
                        label: Text(
                          context.tr(
                            item.limit == null
                                ? 'Définir un plafond'
                                : 'Modifier le plafond',
                          ),
                        ),
                      ),
                    if (canEdit) const SizedBox(height: 8),
                    OutlinedButton.icon(
                      onPressed: () => Navigator.push(
                        context,
                        MaterialPageRoute<void>(
                          builder: (_) => ExpensesScreen(
                            initialRange: DateTimeRange(
                              start: widget.month,
                              end: insights.end,
                            ),
                            initialCategory: item.category,
                          ),
                        ),
                      ),
                      icon: const Icon(Icons.receipt_long_outlined),
                      label: Text(context.tr('Voir les dépenses')),
                    ),
                  ],
                ),
              ),
      ),
    );
  }
}
