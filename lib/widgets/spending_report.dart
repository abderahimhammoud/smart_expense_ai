import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../language.dart';
import '../services/budget_calc.dart';
import '../services/statistics_period.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';

class SpendingReport extends StatelessWidget {
  const SpendingReport({super.key, required this.stats, required this.budget});
  final PeriodStats stats;
  final BudgetInfo budget;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final title = context.tr('Rapport de dépenses');
    final peak = stats.peak;
    final lines = [
      stats.period.dates,
      '',
      '${context.tr('Total dépensé')} · ${formatMad(stats.total)}',
      '${context.tr('Transactions')} · ${stats.expenses.length}',
      if (budget.hasBudget)
        '${context.tr('Budget')} · ${formatMad(budget.limit!)}',
      if (stats.expenses.isNotEmpty) ...[
        '${context.tr('Par jour')} · ${formatMad(stats.daily)} (${stats.elapsedDays} ${context.tr('j')})',
        '${context.tr('Par transaction')} · ${formatMad(stats.average)}',
        if (peak != null)
          '${context.tr('Pic du')} ${formatDate(peak.key)} · ${formatMad(peak.value)}',
        '',
        context.tr('Dépenses par catégorie'),
        for (final item in stats.categories)
          '${context.tr(item.key)} · ${formatMad(item.value)}',
      ] else
        context.tr('Aucune dépense pour cette période.'),
    ];
    final body = lines.join('\n');
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(kSpace20, 0, kSpace20, kSpace24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(child: Text(title, style: text.titleLarge)),
                IconButton(
                  tooltip: context.tr('Fermer'),
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
            SelectableText(body, style: text.bodyLarge?.copyWith(height: 1.6)),
            const SizedBox(height: kSpace20),
            FilledButton.icon(
              icon: const Icon(Icons.copy_outlined),
              label: Text(context.tr('Copier le rapport')),
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: '$title\n$body'));
                if (!context.mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text(context.tr('Rapport copié'))),
                );
                Navigator.pop(context);
              },
            ),
          ],
        ),
      ),
    );
  }
}

class SavingsPreview extends StatefulWidget {
  const SavingsPreview({
    super.key,
    required this.category,
    required this.onOpen,
  });
  final MapEntry<String, double> category;
  final VoidCallback onOpen;

  @override
  State<SavingsPreview> createState() => _SavingsPreviewState();
}

class _SavingsPreviewState extends State<SavingsPreview> {
  int rate = 10;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final category = widget.category;
    final savings = formatMad(category.value * rate / 100);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          context.tr('Simuler une économie'),
          style: theme.textTheme.titleMedium,
        ),
        const SizedBox(height: kSpace8),
        Text('${context.tr(category.key)} · ${formatMad(category.value)}'),
        Text(
          context.tr('Réduire les dépenses de cette catégorie de'),
          style: theme.textTheme.bodySmall,
        ),
        const SizedBox(height: kSpace4),
        Wrap(
          spacing: kSpace8,
          children: [
            for (final value in [5, 10, 15])
              ChoiceChip(
                label: Text(
                  '$value %',
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: rate == value
                        ? theme.colorScheme.onSecondaryContainer
                        : theme.colorScheme.onSurface,
                  ),
                ),
                selectedColor: theme.colorScheme.secondaryContainer,
                selected: rate == value,
                showCheckmark: false,
                onSelected: (_) => setState(() => rate = value),
              ),
          ],
        ),
        const SizedBox(height: kSpace8),
        Semantics(
          liveRegion: true,
          child: Container(
            padding: const EdgeInsets.all(kSpace12),
            decoration: const BoxDecoration(
              color: AppColors.lime,
              borderRadius: AppRadii.field,
            ),
            child: Text(
              fillMessage(context.tr('Économie estimée : {0}'), [savings]),
              style: theme.textTheme.titleMedium?.copyWith(
                color: AppColors.ink,
              ),
            ),
          ),
        ),
        const SizedBox(height: kSpace12),
        OutlinedButton.icon(
          onPressed: widget.onOpen,
          icon: const Icon(Icons.receipt_long_outlined),
          label: Text(context.tr('Voir les dépenses')),
        ),
      ],
    );
  }
}
