
class CategoryRule {
  final String keyword;
  final String category;
  final bool isUser;

  const CategoryRule({
    required this.keyword,
    required this.category,
    this.isUser = false,
  });

  // Créer une copie avec des modifications
  CategoryRule copyWith({
    String? keyword,
    String? category,
    bool? isUser,
  }) {
    return CategoryRule(
      keyword: keyword ?? this.keyword,
      category: category ?? this.category,
      isUser: isUser ?? this.isUser,
    );
  }

  // Convertir la règle en JSON
  Map<String, dynamic> toJson() {
    return {
      'keyword': keyword,
      'category': category,
      'isUser': isUser,
    };
  }

  // Reconstruire une règle depuis JSON
  factory CategoryRule.fromJson(Map<String, dynamic> json) {
    return CategoryRule(
      keyword: json['keyword'] as String,
      category: json['category'] as String,
      isUser: json['isUser'] as bool? ?? false,
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is CategoryRule &&
            other.keyword == keyword &&
            other.category == category &&
            other.isUser == isUser;
  }

  @override
  int get hashCode => Object.hash(keyword, category, isUser);
}
