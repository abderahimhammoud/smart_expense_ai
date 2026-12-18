import 'package:flutter/material.dart';

import '../models/app_category.dart';
import '../models/expense.dart';
import '../theme/app_theme.dart';
import '../utils/expense_filters.dart';
import '../utils/formatters.dart';
import 'category_chip.dart';

/// Sélection locale de la liste. La feuille travaille sur une copie.
class ExpenseFilters {
  ExpenseFilters();
  ExpenseFilters.copy(ExpenseFilters other)
    : query = other.query,
      category = other.category,
      range = other.range,
      minimum = other.minimum,
      maximum = other.maximum,
      sort = other.sort;

  String query = '';
  String? category;
  DateTimeRange? range;
  double? minimum;
  double? maximum;
  SortOrder sort = SortOrder.dateDesc;

  bool get active =>
      query.trim().isNotEmpty ||
      category != null ||
      range != null ||
      minimum != null ||
      maximum != null ||
      sort != SortOrder.dateDesc;

  List<Expense> results(List<Expense> source) {
    final items = applyFilters(
      source,
      query: query,
      category: category,
      range: range,
      sort: sort,
    );
    if (minimum != null || maximum != null) {
      items.removeWhere(
        (e) =>
            (minimum != null && e.amountMad < minimum!) ||
            (maximum != null && e.amountMad > maximum!),
      );
    }
    return items;
  }
}

class FilterBar extends StatelessWidget {
  const FilterBar({
    super.key,
    required this.selection,
    required this.onChanged,
    this.expanded = false,
  });
  final ExpenseFilters selection;
  final ValueChanged<ExpenseFilters> onChanged;
  final bool expanded;

  Future<void> _pickCustomRange(BuildContext context) async {
    final now = DateTime.now();
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2000),
      lastDate: DateTime(now.year + 5, 12, 31),
      initialDateRange: selection.range ?? monthRange(now),
      helpText: 'Période personnalisée',
      saveText: 'Valider',
      cancelText: 'Annuler',
      confirmText: 'Valider',
      fieldStartLabelText: 'Début',
      fieldEndLabelText: 'Fin',
      errorInvalidRangeText: 'La fin doit suivre le début.',
      errorFormatText: 'Date invalide',
      errorInvalidText: 'Date hors limites',
    );
    if (!context.mounted ||
        picked == null ||
        picked.end.isBefore(picked.start)) {
      return;
    }
    onChanged(ExpenseFilters.copy(selection)..range = picked);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final now = DateTime.now();
    final current = monthRange(now);
    final previous = previousMonthRange(now);
    final range = selection.range;
    bool matches(DateTimeRange r) =>
        range != null &&
        DateUtils.isSameDay(range.start, r.start) &&
        DateUtils.isSameDay(range.end, r.end);
    final custom = range != null && !matches(current) && !matches(previous);
    Widget period(String label, bool selected, VoidCallback tap) =>
        ExpenseFilterChip(label: label, selected: selected, onTap: tap);
    Widget options(List<Widget> chips) {
      if (expanded) return Wrap(spacing: kSpace8, children: chips);
      return SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(spacing: kSpace8, children: chips),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (expanded) Text('Période', style: theme.textTheme.titleMedium),
        options([
          period(
            'Toutes les dates',
            range == null,
            () => onChanged(ExpenseFilters.copy(selection)..range = null),
          ),
          for (final (label, dates) in [
            ('Mois courant', current),
            ('Mois précédent', previous),
          ])
            period(
              label,
              matches(dates),
              () => onChanged(
                ExpenseFilters.copy(selection)
                  ..range = matches(dates) ? null : dates,
              ),
            ),
          period(
            custom
                ? '${formatDate(range.start)} – ${formatDate(range.end)}'
                : 'Personnalisé',
            custom,
            () => _pickCustomRange(context),
          ),
        ]),
        if (expanded) ...[
          const SizedBox(height: kSpace12),
          Text('Catégorie', style: theme.textTheme.titleMedium),
        ],
        options([
          CategoryChip(
            name: 'Toutes',
            selected: selection.category == null,
            onTap: () =>
                onChanged(ExpenseFilters.copy(selection)..category = null),
          ),
          for (final name in AppCategory.names)
            CategoryChip(
              name: name,
              selected: selection.category == name,
              onTap: () => onChanged(
                ExpenseFilters.copy(selection)
                  ..category = selection.category == name ? null : name,
              ),
            ),
        ]),
      ],
    );
  }
}
