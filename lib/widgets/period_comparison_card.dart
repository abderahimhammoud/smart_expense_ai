import '../language.dart';

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../services/statistics_period.dart';
import '../services/stats_service.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import 'statistics_period_selector.dart';

String signedMad(double amount) =>
    '${amount > 0 ? "+" : ""}${formatMad(amount)}';

class PeriodComparisonCard extends StatelessWidget {
  const PeriodComparisonCard({
    super.key,
    required this.a,
    required this.b,
    required this.rows,
    required this.changeA,
    required this.changeB,
  });
  final PeriodStats a, b;
  final List<ComparisonRow> rows;
  final ValueChanged<StatisticsPeriod> changeA, changeB;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    Widget pair(String title, double first, double second, String variation) {
      final peak = math.max(first, second);
      return Column(
        key: ValueKey(title),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title, style: theme.textTheme.titleMedium),
          for (final (name, amount, color) in [
            ('A', first, AppColors.ai),
            ('B', second, AppColors.lime),
          ]) ...[
            const SizedBox(height: kSpace8),
            Text('$name · ${formatMad(amount)}'),
            const SizedBox(height: kSpace4),
            TweenAnimationBuilder<double>(
              duration: AppMotion.duration(context, AppMotion.progress),
              curve: AppMotion.enter,
              tween: Tween(begin: 0, end: peak == 0 ? 0 : amount / peak),
              builder: (_, value, _) => LinearProgressIndicator(
                value: AppMotion.reduced(context)
                    ? (peak == 0 ? 0 : amount / peak)
                    : value,
                color: color,
                backgroundColor: theme.colorScheme.surfaceContainerHighest,
                minHeight: 7,
                borderRadius: AppRadii.small,
              ),
            ),
          ],
          const SizedBox(height: kSpace8),
          Text(
            '${context.tr('Écart')} B − A · ${signedMad(second - first)} · $variation',
            style: theme.textTheme.bodySmall,
          ),
        ],
      );
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(kSpace16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              context.tr('Comparaison des périodes'),
              style: theme.textTheme.titleMedium,
            ),
            if (b.elapsedDays < b.period.days)
              Text(
                context.tr('La période A est prise en compte en entier.'),
                style: theme.textTheme.bodySmall,
              ),
            const SizedBox(height: kSpace16),
            if (b.period.kind == PeriodKind.month) ...[
              MonthSelector(
                label: context.tr('Période A'),
                period: a.period,
                onChanged: changeA,
              ),
              const SizedBox(height: kSpace12),
              MonthSelector(
                label: context.tr('Période B'),
                period: b.period,
                onChanged: changeB,
              ),
            ] else ...[
              Text('A · ${context.month(a.period.label)}'),
              Text('B · ${context.month(b.period.label)}'),
            ],
            const SizedBox(height: kSpace16),
            if (rows.isEmpty)
              Text(context.tr('Aucune dépense à comparer pour ces périodes.'))
            else ...[
              pair(
                context.tr('Total'),
                a.total,
                b.total,
                a.total == 0
                    ? context.tr('Sans référence')
                    : changeLabel(b.total, a.total),
              ),
              if (rows.isNotEmpty)
                ExpansionTile(
                  tilePadding: EdgeInsets.zero,
                  title: Text(context.tr('Détails par catégorie')),
                  children: [
                    for (final row in rows) ...[
                      const Divider(height: kSpace32),
                      pair(
                        context.tr(row.category),
                        row.amountA,
                        row.amountB,
                        row.deltaPct == null
                            ? context.tr('Sans référence')
                            : '${row.deltaPct! > 0 ? "+" : ""}${row.deltaPct!.toStringAsFixed(1).replaceAll('.', ',')} %',
                      ),
                    ],
                  ],
                ),
            ],
          ],
        ),
      ),
    );
  }
}
