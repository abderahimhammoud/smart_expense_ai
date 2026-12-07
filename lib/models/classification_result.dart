
class ClassificationResult {
  final String category;
  final String? matchedKeyword;
  final bool isUserRule;
  final bool isSimulation;
  final List<String> allMatches;

  const ClassificationResult({
    required this.category,
    this.matchedKeyword,
    required this.isUserRule,
    this.isSimulation = true,
    this.allMatches = const [],
  });
}
