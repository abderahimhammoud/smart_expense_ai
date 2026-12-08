
class Budget {
  final String month;
  final double limitMad ;

  const Budget({
    required this.month,
    required this.limitMad,
  });

  // Créer une copie avec certaines modifications
  Budget copyWith({
    String? month,
    double? limitMad,
  }) {
    return Budget(
      month: month ?? this.month,
      limitMad: limitMad ?? this.limitMad,
    );
  }

  // Convertir le budget en JSON
  Map<String, dynamic> toJson() {
    return {
      'month': month,
      'limitMad': limitMad,
    };
  }

  // Créer un budget depuis JSON
  factory Budget.fromJson(Map<String, dynamic> json) {
    return Budget(
      month: json['month'] as String,
      limitMad: (json['limitMad'] as num).toDouble(),
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is Budget &&
            other.month == month &&
            other.limitMad == limitMad;
  }

  @override
  int get hashCode => Object.hash(month, limitMad);
}
