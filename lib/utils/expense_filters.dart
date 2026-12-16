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

/// Applique le tri demandé sur une copie de la liste.
List<Expense> applyFilters(
  List<Expense> expenses, {
  SortOrder sort = SortOrder.dateDesc,
}) {
  final result = List<Expense>.from(expenses);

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
