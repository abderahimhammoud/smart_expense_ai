import '../language.dart';

import 'package:flutter/material.dart';

import '../services/statistics_period.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';

class MonthSelector extends StatelessWidget {
  const MonthSelector({
    super.key,
    required this.label,
    required this.period,
    required this.onChanged,
  });
  final String label;
  final StatisticsPeriod period;
  final ValueChanged<StatisticsPeriod> onChanged;
  @override
  Widget build(BuildContext context) {
    final today = DateTime.now();
    final months = List.generate(
      24,
      (i) => DateTime(today.year, today.month - i),
    );
    if (!months.contains(period.start)) months.add(period.start);
    return DropdownButtonFormField<DateTime>(
      key: ValueKey((label, period.start)),
      initialValue: period.start,
      isExpanded: true,
      decoration: InputDecoration(labelText: label),
      items: [
        for (final date in months)
          DropdownMenuItem(
            value: date,
            child: Text(
              MediaQuery.textScalerOf(context).scale(14) > 18
                  ? '${date.month.toString().padLeft(2, "0")}/${date.year}'
                  : context.month(monthLabel(monthKey(date))),
            ),
          ),
      ],
      onChanged: (d) {
        if (d != null) {
          onChanged(StatisticsPeriod.calendar(PeriodKind.month, d));
        }
      },
    );
  }
}

class StatisticsPeriodSelector extends StatelessWidget {
  const StatisticsPeriodSelector({
    super.key,
    required this.period,
    required this.onChanged,
  });
  final StatisticsPeriod period;
  final ValueChanged<StatisticsPeriod> onChanged;
  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final previous = period.shift(-1), next = period.shift(1);
    final monthly = period.kind == PeriodKind.month;
    final first = monthly ? DateTime(now.year, now.month - 23) : DateTime(2020);
    final canAdvance = period.kind == PeriodKind.custom
        ? !next.end.isAfter(now)
        : !next.start.isAfter(now);
    final narrow =
        MediaQuery.textScalerOf(context).scale(360) >
        MediaQuery.sizeOf(context).width;
    final controls = [
      IconButton(
        tooltip: context.tr('Période précédente'),
        onPressed: previous.start.isBefore(first)
            ? null
            : () => onChanged(previous),
        icon: const Icon(Icons.chevron_left),
      ),
      IconButton(
        tooltip: context.tr('Période suivante'),
        onPressed: canAdvance ? () => onChanged(next) : null,
        icon: const Icon(Icons.chevron_right),
      ),
    ];
    final title = monthly
        ? MonthSelector(
            label: context.tr('Mois analysé'),
            period: period,
            onChanged: onChanged,
          )
        : Text(
            context.month(period.label),
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleMedium,
          );
    return Column(
      children: [
        Wrap(
          alignment: WrapAlignment.center,
          spacing: kSpace8,
          runSpacing: kSpace4,
          children: [
            for (final (kind, name) in [
              (PeriodKind.week, context.tr('Semaine')),
              (PeriodKind.month, context.tr('Mois')),
              (PeriodKind.year, context.tr('Année')),
            ])
              ChoiceChip(
                showCheckmark: false,
                label: Text(
                  name,
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(
                    color: period.kind == kind
                        ? Theme.of(context).colorScheme.onSecondaryContainer
                        : Theme.of(context).colorScheme.onSurface,
                  ),
                ),
                selected: period.kind == kind,
                onSelected: (_) =>
                    onChanged(StatisticsPeriod.calendar(kind, now)),
              ),
            IconButton(
              tooltip: context.tr('Période personnalisée'),
              isSelected: period.kind == PeriodKind.custom,
              icon: const Icon(Icons.date_range_outlined),
              onPressed: () async {
                final range = await showDateRangePicker(
                  context: context,
                  firstDate: DateTime(2020),
                  lastDate: now,
                  helpText: context.tr('Période personnalisée'),
                  saveText: context.tr('Appliquer'),
                  cancelText: context.tr('Annuler'),
                  confirmText: context.tr('Valider'),
                );
                if (context.mounted && range != null) {
                  onChanged(StatisticsPeriod.custom(range));
                }
              },
            ),
          ],
        ),
        const SizedBox(height: kSpace12),
        if (narrow) ...[
          title,
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: controls,
          ),
        ] else
          Row(
            children: [
              controls.first,
              Expanded(child: title),
              controls.last,
            ],
          ),
        if (monthly || period.kind == PeriodKind.year)
          Padding(
            padding: const EdgeInsets.only(top: kSpace8),
            child: Text(
              period.dates,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
      ],
    );
  }
}
