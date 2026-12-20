import 'package:flutter/material.dart' show DateTimeRange;

import '../models/expense.dart';
import 'input_normalization.dart';

enum SortOrder { dateDesc, dateAsc, amountDesc, amountAsc }

extension SortOrderLabel on SortOrder {
  String get label {
    switch (this) {
      case SortOrder.dateDesc:
        return 'Date récente';
      case SortOrder.dateAsc:
        return 'Date ancienne';
      case SortOrder.amountDesc:
        return 'Montant décroissant';
      case SortOrder.amountAsc:
        return 'Montant croissant';
    }
  }
}

/// Retourne la plage du mois de [reference], de 00:00 le premier jour
/// à 23:59:59.999 le dernier jour.
DateTimeRange monthRange(DateTime reference) {
  final firstDay = DateTime(reference.year, reference.month, 1);
  final lastDay = DateTime(reference.year, reference.month + 1, 0);

  return DateTimeRange(
    start: firstDay,
    end: DateTime(lastDay.year, lastDay.month, lastDay.day, 23, 59, 59, 999),
  );
}

/// Retourne la plage du mois précédant celui de [reference].
DateTimeRange previousMonthRange(DateTime reference) {
  return monthRange(DateTime(reference.year, reference.month - 1, 1));
}

/// Filtre par description, catégorie et période, puis applique le tri demandé.
List<Expense> applyFilters(
  List<Expense> expenses, {
  String query = '',
  String? category,
  DateTimeRange? range,
  SortOrder sort = SortOrder.dateDesc,
}) {
  final needle = normalizeSearch(query);
  final hasCategory = category != null && category.isNotEmpty;

  DateTime dayOf(DateTime date) => DateTime(date.year, date.month, date.day);

  final start = range == null ? null : dayOf(range.start);
  final end = range == null ? null : dayOf(range.end);

  final result = expenses.where((e) {
    if (needle.isNotEmpty && !normalizeSearch(e.description).contains(needle)) {
      return false;
    }
    if (hasCategory && e.category != category) {
      return false;
    }
    if (start != null && end != null) {
      final day = dayOf(e.date.toLocal());
      if (day.isBefore(start) || day.isAfter(end)) {
        return false;
      }
    }
    return true;
  }).toList();

  int compare(Expense a, Expense b) {
    final primary = switch (sort) {
      SortOrder.dateDesc => b.date.compareTo(a.date),
      SortOrder.dateAsc => a.date.compareTo(b.date),
      SortOrder.amountDesc => b.amountMad.compareTo(a.amountMad),
      SortOrder.amountAsc => a.amountMad.compareTo(b.amountMad),
    };
    return primary != 0 ? primary : a.id.compareTo(b.id);
  }

  result.sort(compare);
  return result;
}
