import 'package:flutter/material.dart';

import '../models/app_category.dart';
import 'brand.dart';
import '../utils/expense_filters.dart';
import '../utils/formatters.dart';

/// Barre de filtres de la liste des dépenses : catégorie, période,
/// compteur et total filtré.
class FilterBar extends StatelessWidget {
  const FilterBar({
    super.key,
    required this.selectedCategory,
    required this.dateRange,
    required this.resultCount,
    required this.total,
    required this.onCategoryChanged,
    required this.onDateRangeChanged,
    required this.onReset,
  });

  final String? selectedCategory;
  final DateTimeRange? dateRange;
  final int resultCount;
  final double total;
  final ValueChanged<String?> onCategoryChanged;
  final ValueChanged<DateTimeRange?> onDateRangeChanged;
  final VoidCallback onReset;

  bool get _hasActiveFilters => selectedCategory != null || dateRange != null;

  bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  bool _sameRange(DateTimeRange? a, DateTimeRange? b) {
    if (a == null || b == null) return a == b;
    return _sameDay(a.start, b.start) && _sameDay(a.end, b.end);
  }

  Future<void> _pickCustomRange(BuildContext context) async {
    final now = DateTime.now();
    final current = monthRange(now);
    final initial = dateRange ?? current;
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2000),
      lastDate: DateTime(now.year + 5, 12, 31),
      initialDateRange: DateTimeRange(
        start: DateTime(
          initial.start.year,
          initial.start.month,
          initial.start.day,
        ),
        end: DateTime(initial.end.year, initial.end.month, initial.end.day),
      ),
    );
    if (picked == null) return;
    onDateRangeChanged(
      DateTimeRange(
        start: DateTime(
          picked.start.year,
          picked.start.month,
          picked.start.day,
        ),
        end: DateTime(
          picked.end.year,
          picked.end.month,
          picked.end.day,
          23,
          59,
          59,
          999,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final currentMonth = monthRange(now);
    final lastMonth = previousMonthRange(now);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Filtres par catégorie.
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: pageInsets(context, bottom: 0).copyWith(top: 0),
          child: Row(
            children: [
              FilterChip(
                label: const Text('Toutes'),
                selected: selectedCategory == null,
                onSelected: (_) => onCategoryChanged(null),
                visualDensity: VisualDensity.compact,
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              for (final category in AppCategory.names) ...[
                const SizedBox(width: 8),
                FilterChip(
                  label: Text(category),
                  selected: selectedCategory == category,
                  onSelected: (_) => onCategoryChanged(
                    selectedCategory == category ? null : category,
                  ),
                  visualDensity: VisualDensity.compact,
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 4),
        // Filtres par période.
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: pageInsets(context, bottom: 0).copyWith(top: 0),
          child: Row(
            children: [
              FilterChip(
                avatar: const Icon(Icons.calendar_today, size: 16),
                label: const Text('Mois courant'),
                selected: _sameRange(dateRange, currentMonth),
                onSelected: (_) => onDateRangeChanged(
                  _sameRange(dateRange, currentMonth) ? null : currentMonth,
                ),
                visualDensity: VisualDensity.compact,
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              const SizedBox(width: 8),
              FilterChip(
                label: const Text('Mois précédent'),
                selected: _sameRange(dateRange, lastMonth),
                onSelected: (_) => onDateRangeChanged(
                  _sameRange(dateRange, lastMonth) ? null : lastMonth,
                ),
                visualDensity: VisualDensity.compact,
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              const SizedBox(width: 8),
              FilterChip(
                avatar: const Icon(Icons.date_range, size: 16),
                label: const Text('Personnalisé'),
                selected:
                    dateRange != null &&
                    !_sameRange(dateRange, currentMonth) &&
                    !_sameRange(dateRange, lastMonth),
                onSelected: (_) => _pickCustomRange(context),
                visualDensity: VisualDensity.compact,
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
            ],
          ),
        ),
        // Compteur, total filtré et réinitialisation.
        Padding(
          padding: pageInsets(context, bottom: 0),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  '${resultCount <= 1 ? '$resultCount résultat' : '$resultCount résultats'} • Total : ${formatMad(total)}',
                  style: Theme.of(context).textTheme.labelLarge
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
              ),
              if (_hasActiveFilters)
                TextButton.icon(
                  onPressed: onReset,
                  icon: const Icon(Icons.refresh, size: 16),
                  label: const Text('Réinitialiser'),
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
