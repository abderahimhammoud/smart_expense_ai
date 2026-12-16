import '../models/expense.dart';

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

/// Filtre par description (insensible à la casse) puis applique le tri demandé.
List<Expense> applyFilters(
  List<Expense> expenses, {
  String query = '',
  SortOrder sort = SortOrder.dateDesc,
}) {
  final needle = query.toLowerCase();
  final result = expenses
      .where((e) => e.description.toLowerCase().contains(needle))
      .toList();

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
