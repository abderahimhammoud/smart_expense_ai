import '../language.dart';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/expense_provider.dart';
import '../theme/app_theme.dart';
import '../utils/expense_filters.dart';
import 'category_chip.dart';
import 'filter_bar.dart';

class ExpenseFilterSheet extends StatefulWidget {
  const ExpenseFilterSheet({super.key, required this.initial});
  final ExpenseFilters initial;

  @override
  State<ExpenseFilterSheet> createState() => _ExpenseFilterSheetState();
}

class _ExpenseFilterSheetState extends State<ExpenseFilterSheet> {
  late ExpenseFilters draft = ExpenseFilters.copy(widget.initial);
  late final minimum = TextEditingController(text: _format(draft.minimum));
  late final maximum = TextEditingController(text: _format(draft.maximum));

  String _format(double? n) => n?.toString().replaceAll('.', ',') ?? '';

  @override
  void dispose() {
    minimum.dispose();
    maximum.dispose();
    super.dispose();
  }

  void _reset() {
    minimum.clear();
    maximum.clear();
    setState(() => draft = ExpenseFilters());
  }

  double? _amount(TextEditingController field) {
    final value = field.text.trim().replaceAll(',', '.');
    if (!RegExp(r'^\d+(\.\d{1,2})?$').hasMatch(value)) return null;
    final amount = double.tryParse(value);
    return amount != null && amount.isFinite ? amount : null;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final items = context.watch<ExpenseProvider>().all;
    final low = _amount(minimum);
    final high = _amount(maximum);
    final invalid =
        (low == null && minimum.text.trim().isNotEmpty) ||
        (high == null && maximum.text.trim().isNotEmpty);
    final reversed = low != null && high != null && low > high;
    final error = invalid
        ? 'Saisissez un montant positif ou nul avec deux décimales au maximum.'
        : reversed
        ? 'Le minimum dépasse le maximum.'
        : null;
    final preview = ExpenseFilters.copy(draft)
      ..minimum = low
      ..maximum = high;
    final count = error == null ? preview.results(items).length : 0;
    Widget field(String label, TextEditingController controller) => TextField(
      controller: controller,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      textInputAction: controller == minimum
          ? TextInputAction.next
          : TextInputAction.done,
      decoration: InputDecoration(labelText: label),
      onChanged: (_) => setState(() {}),
    );
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          kSpace20,
          kSpace8,
          kSpace20,
          kSpace24,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    context.tr('Filtres'),
                    style: theme.textTheme.headlineSmall,
                  ),
                ),
                IconButton(
                  tooltip: context.tr('Fermer'),
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
            if (draft.query.trim().isNotEmpty)
              Text(fillMessage(context.tr('Recherche · {0}'), [draft.query])),
            const SizedBox(height: kSpace12),
            FilterBar(
              selection: draft,
              expanded: true,
              onChanged: (value) => setState(() => draft = value),
            ),
            const SizedBox(height: kSpace16),
            Text(
              context.tr('Montant (MAD)'),
              style: theme.textTheme.titleMedium,
            ),
            const SizedBox(height: kSpace12),
            LayoutBuilder(
              builder: (context, bounds) {
                final vertical =
                    bounds.maxWidth <
                    MediaQuery.textScalerOf(context).scale(260);
                final fields = [
                  field(context.tr('Minimum'), minimum),
                  field(context.tr('Maximum'), maximum),
                ];
                if (vertical) {
                  return Column(spacing: kSpace12, children: fields);
                }
                return Row(
                  spacing: kSpace12,
                  children: [
                    for (final input in fields) Expanded(child: input),
                  ],
                );
              },
            ),
            if (error != null)
              Semantics(
                liveRegion: true,
                child: Text(
                  error,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.error,
                  ),
                ),
              ),
            const SizedBox(height: kSpace16),
            Text(
              context.tr('Ordre de tri'),
              style: theme.textTheme.titleMedium,
            ),
            Wrap(
              spacing: kSpace8,
              children: [
                for (final sort in SortOrder.values)
                  ExpenseFilterChip(
                    label: context.tr(sort.label),
                    selected: draft.sort == sort,
                    onTap: () => setState(() => draft.sort = sort),
                  ),
              ],
            ),
            const SizedBox(height: kSpace12),
            if (error == null)
              Semantics(
                liveRegion: true,
                child: Text(
                  '$count résultat${count > 1 ? 's' : ''}',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleMedium,
                ),
              ),
            const SizedBox(height: kSpace12),
            FilledButton(
              onPressed: error != null
                  ? null
                  : () => Navigator.pop(context, preview),
              child: Text(
                context.tr('Appliquer les filtres'),
                textAlign: TextAlign.center,
              ),
            ),
            TextButton(
              onPressed: _reset,
              child: Text(context.tr('Réinitialiser')),
            ),
          ],
        ),
      ),
    );
  }
}
