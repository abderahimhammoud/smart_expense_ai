
class Expense {
  final String id;
  final String description;
  final double amountMad;
  final DateTime date;
  final String category;

  const Expense({
    required this.id,
    required this.description,
    required this.amountMad,
    required this.date,
    required this.category,
  });

  // Créer une copie en modifiant certains champs
  Expense copyWith({
    String? id,
    String? description,
    double? amountMad,
    DateTime? date,
    String? category,
  }) {
    return Expense(
      id: id ?? this.id,
      description: description ?? this.description,
      amountMad: amountMad ?? this.amountMad,
      date: date ?? this.date,
      category: category ?? this.category,
    );
  }

  // Transformer l'objet en Map pour le stockage JSON
  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'description': description,
      'amountMad': amountMad,
      'date': date.toIso8601String(),
      'category': category,
    };
  }

  // Reconstruire un Expense depuis une Map JSON
  factory Expense.fromJson(Map<String, dynamic> json) {
    return Expense(
      id: json['id'] as String,
      description: json['description'] as String,
      amountMad: (json['amountMad'] as num).toDouble(),
      date: DateTime.parse(json['date'] as String),
      category: json['category'] as String,
    );
  }

  // Comparer deux dépenses selon leurs valeurs
  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is Expense &&
            other.id == id &&
            other.description == description &&
            other.amountMad == amountMad &&
            other.date == date &&
            other.category == category;
  }

  @override
  int get hashCode => Object.hash(
        id,
        description,
        amountMad,
        date,
        category,
      );
}
