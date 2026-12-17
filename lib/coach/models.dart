enum CoachMode { noBudget, normal, overBudget, lastDay, emptyMonth }

enum CoachStatus { green, orange, red }

enum Severity { info, warning, alert }

enum Source { offline, online }

class FixedCost {
  final String id, name;
  final double amountMad;
  const FixedCost(this.id, this.name, this.amountMad);
  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'amount': amountMad,
  };
  factory FixedCost.fromJson(Map<String, dynamic> data) =>
      FixedCost(data['id'], data['name'], (data['amount'] as num).toDouble());
}

class AllowanceInfo {
  final CoachMode mode;
  final double? limit, projectedEndOfMonth;
  final DateTime? exceedDate;
  final double spentBeforeToday,
      spentToday,
      fixedRemaining,
      available,
      dailyAllowance,
      requiredDailyCut;
  final int daysLeft, daysInMonth;
  const AllowanceInfo({
    required this.mode,
    required this.limit,
    required this.projectedEndOfMonth,
    required this.exceedDate,
    required this.spentBeforeToday,
    required this.spentToday,
    required this.fixedRemaining,
    required this.available,
    required this.dailyAllowance,
    required this.requiredDailyCut,
    required this.daysLeft,
    required this.daysInMonth,
  });
  double get leftToday => dailyAllowance - spentToday;
  double get remaining => available - spentToday;
  double get excess => remaining < 0 ? -remaining : 0;
  CoachStatus get status => leftToday < 0
      ? CoachStatus.red
      : leftToday < dailyAllowance * .3
      ? CoachStatus.orange
      : CoachStatus.green;
}

class Tip {
  final String ruleId, text, category;
  String get id => '$ruleId:$category';
  final Map<String, num> evidence;
  final double estimatedSavingMad;
  final Severity severity;
  final DateTime createdAt;
  const Tip(
    this.ruleId,
    this.text,
    this.evidence,
    this.estimatedSavingMad,
    this.severity,
    this.createdAt, {
    this.category = '',
  });
}

class CoachAnswer {
  final String text;
  final Source source;
  final List<Tip>? tips;
  const CoachAnswer(this.text, {this.source = Source.offline, this.tips});
}

class ChatMessage {
  final String role, text;
  final Source source;
  const ChatMessage(this.role, this.text, [this.source = Source.offline]);
}
