enum BudgetStatus { none, ok, warning, exceeded }

enum BudgetAlert { none, warning, nearLimit, reached, exceeded }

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

  BudgetAlert get alert {
    if (!hasBudget) return BudgetAlert.none;
    final used = (spent * 100).round();
    final cap = (limit! * 100).round();
    if (used > cap) return BudgetAlert.exceeded;
    if (used == cap) return BudgetAlert.reached;
    if (used * 10 >= cap * 9) return BudgetAlert.nearLimit;
    if (used * 10 >= cap * 8) return BudgetAlert.warning;
    return BudgetAlert.none;
  }
}

class BudgetCalc {
  const BudgetCalc._();

  static BudgetInfo calculate({required double? limit, required double spent}) {
    spent = (spent * 100).round() / 100;
    if (limit != null) limit = (limit * 100).round() / 100;
    if (limit == null || limit <= 0) {
      return BudgetInfo(
        limit: null,
        spent: spent,
        remaining: null,
        ratio: null,
        status: BudgetStatus.none,
      );
    }

    final used = (spent * 100).round();
    final cap = (limit * 100).round();
    final remaining = (cap - used) / 100;
    final ratio = used / cap;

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
