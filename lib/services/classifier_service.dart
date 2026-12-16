import '../models/category_rule.dart';
import '../models/classification_result.dart';

/// Normalise un texte :
/// - minuscules
/// - suppression des accents
/// - ponctuation remplacée par des espaces
/// - espaces multiples supprimés
String normalize(String s) {
  const from = 'àâäéèêëîïôöùûüç';
  const to = 'aaaeeeeiioouuuc';

  var out = s.toLowerCase().trim();

  for (var i = 0; i < from.length; i++) {
    out = out.replaceAll(from[i], to[i]);
  }

  return out
      .replaceAll(RegExp(r'[^a-z0-9 ]'), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
}

/// Classifie une dépense à partir de sa description
/// et d'une liste de règles.
///
/// Les règles utilisateur doivent être placées en premier.
ClassificationResult classify(String description, List<CategoryRule> rules) {
  final normalizedDescription = normalize(description);

  // Espaces autour pour rechercher des mots entiers.
  final text = ' $normalizedDescription ';

  CategoryRule? best;
  var bestLen = 0;

  // Toutes les correspondances trouvées.
  final List<String> allMatches = [];

  for (final rule in rules) {
    final keyword = normalize(rule.keyword);

    if (keyword.isEmpty) continue;

    // Vérification du mot entier ou de l'expression.
    final matches = text.contains(' $keyword ');

    if (!matches) continue;

    // Éviter les doublons dans allMatches.
    if (!allMatches.contains(rule.keyword)) {
      allMatches.add(rule.keyword);
    }

    // La correspondance la plus longue gagne.
    // À égalité, la première règle reste prioritaire.
    if (keyword.length > bestLen) {
      best = rule;
      bestLen = keyword.length;
    }
  }

  // Aucune correspondance trouvée.
  if (best == null) {
    return ClassificationResult(
      category: 'Autres',
      matchedKeyword: null,
      isUserRule: false,
      isSimulation: true,
      allMatches: allMatches,
    );
  }

  return ClassificationResult(
    category: best.category,
    matchedKeyword: best.keyword,
    isUserRule: best.isUser,
    isSimulation: true,
    allMatches: allMatches,
  );
}
