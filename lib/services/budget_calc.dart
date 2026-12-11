
enum BudgetStatus {
  none,
  ok,
  warning,
  exceeded,
}

class BudgetInfo {
  final double? limit;
  final double spent;
  final double? remaining;
  final double? ratio;
  final BudgetStatus status;

  const BudgetInfo({
    required this.limit,
    required this.spent,
    required this.remaining,
    required this.ratio,
    required this.status,
  });

  bool get hasBudget => status != BudgetStatus.none;

  bool get isExceeded => status == BudgetStatus.exceeded;
}

class BudgetCalc {
  const BudgetCalc._();

  static BudgetInfo calculate({
    required double? limit,
    required double spent,
  }) {
    // Aucun budget défini
    if (limit == null || limit <= 0) {
      return BudgetInfo(
        limit: null,
        spent: spent,
        remaining: null,
        ratio: null,
        status: BudgetStatus.none,
      );
    }

    final remaining = limit - spent;
    final ratio = spent / limit;

    final BudgetStatus status;

    if (ratio > 1.0) {
      status = BudgetStatus.exceeded;
    } else if (ratio >= 0.8) {
      status = BudgetStatus.warning;
    } else {
      status = BudgetStatus.ok;
    }

    return BudgetInfo(
      limit: limit,
      spent: spent,
      remaining: remaining,
      ratio: ratio,
      status: status,
    );
  }
}
