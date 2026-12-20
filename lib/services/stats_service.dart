import '../models/expense.dart';

/// Représente la comparaison des dépenses d'une catégorie
/// entre deux périodes.
class ComparisonRow {
  final String category;
  final double amountA;
  final double amountB;
  final double delta;
  final double? deltaPct;

  const ComparisonRow({
    required this.category,
    required this.amountA,
    required this.amountB,
    required this.delta,
    required this.deltaPct,
  });
}

/// Service responsable du calcul des statistiques.
///
/// Toutes les méthodes sont statiques et ne dépendent pas de l'interface.
class StatsService {
  /// Calcule le montant total de toutes les dépenses.
  static double total(List<Expense> expenses) {
    return expenses.fold<int>(
          0,
          (sum, expense) => sum + (expense.amountMad * 100).round(),
        ) /
        100;
  }

  /// Calcule le montant total des dépenses pour chaque catégorie.
  static Map<String, double> totalsByCategory(List<Expense> expenses) {
    final Map<String, double> totals = {};

    for (final expense in expenses) {
      totals.update(
        expense.category,
        (currentTotal) =>
            ((currentTotal * 100).round() + (expense.amountMad * 100).round()) /
            100,
        ifAbsent: () => (expense.amountMad * 100).round() / 100,
      );
    }

    return totals;
  }

  /// Retourne les n catégories ayant les montants les plus élevés.
  ///
  /// Les résultats sont triés par ordre décroissant.
  static List<MapEntry<String, double>> topCategories(
    List<Expense> expenses,
    int n,
  ) {
    if (n <= 0) {
      return [];
    }

    final totals = totalsByCategory(expenses);
    final entries = totals.entries.toList();

    entries.sort((a, b) => b.value.compareTo(a.value));

    return entries.take(n).toList();
  }

  /// Compare les dépenses de deux périodes par catégorie.
  ///
  /// delta = amountB - amountA
  /// deltaPct = (delta / amountA) * 100
  ///
  /// Si amountA est égal à zéro, deltaPct vaut null
  /// pour éviter une division par zéro.
  static List<ComparisonRow> comparePeriods(List<Expense> a, List<Expense> b) {
    final totalsA = totalsByCategory(a);
    final totalsB = totalsByCategory(b);

    // Récupère toutes les catégories présentes dans les deux périodes.
    final categories = <String>{...totalsA.keys, ...totalsB.keys};

    final result = <ComparisonRow>[];

    for (final category in categories) {
      final amountA = totalsA[category] ?? 0.0;
      final amountB = totalsB[category] ?? 0.0;

      final delta = amountB - amountA;

      // Le pourcentage n'est pas calculable si amountA vaut zéro.
      final double? deltaPct = amountA == 0 ? null : (delta / amountA) * 100;

      result.add(
        ComparisonRow(
          category: category,
          amountA: amountA,
          amountB: amountB,
          delta: delta,
          deltaPct: deltaPct,
        ),
      );
    }

    return result;
  }
}
