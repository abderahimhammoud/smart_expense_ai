import 'package:flutter_test/flutter_test.dart';
import 'package:smart_expense_ai/models/expense.dart';
import 'package:smart_expense_ai/services/stats_service.dart';

void main() {
  // ============================================================
  // DONNEES DE TEST
  // ============================================================

  // Jeu de données indépendant créé spécialement pour les tests.
  // Ces dépenses permettent de contrôler les montants et les catégories.
  // Elles ne dépendent pas de sampleExpenses dans sample_data.dart.
  // sampleExpenses est destiné à la démonstration de l'application.

  final expenses = [
    Expense(
      id: '1',
      description: 'Taxi',
      amountMad: 25.0,
      date: DateTime(2026, 12, 1),
      category: 'Transport',
    ),
    Expense(
      id: '2',
      description: 'Bus',
      amountMad: 10.0,
      date: DateTime(2026, 12, 2),
      category: 'Transport',
    ),
    Expense(
      id: '3',
      description: 'Lunch',
      amountMad: 40.0,
      date: DateTime(2026, 12, 3),
      category: 'Alimentation',
    ),
    Expense(
      id: '4',
      description: 'Book',
      amountMad: 60.0,
      date: DateTime(2026, 12, 4),
      category: 'Études',
    ),
    Expense(
      id: '5',
      description: 'Coffee',
      amountMad: 15.0,
      date: DateTime(2026, 12, 5),
      category: 'Alimentation',
    ),
  ];

  // Données indépendantes pour tester la comparaison de deux périodes.
  // La période A contient 100 MAD en Transport et 50 MAD en Alimentation.
  // La période B contient 120 MAD en Transport et 30 MAD en Alimentation.

  final periodA = [
    Expense(
      id: 'A1',
      description: 'Taxi',
      amountMad: 100.0,
      date: DateTime(2026, 10, 1),
      category: 'Transport',
    ),
    Expense(
      id: 'A2',
      description: 'Repas',
      amountMad: 50.0,
      date: DateTime(2026, 10, 2),
      category: 'Alimentation',
    ),
  ];

  final periodB = [
    Expense(
      id: 'B1',
      description: 'Taxi',
      amountMad: 120.0,
      date: DateTime(2026, 11, 1),
      category: 'Transport',
    ),
    Expense(
      id: 'B2',
      description: 'Repas',
      amountMad: 30.0,
      date: DateTime(2026, 11, 2),
      category: 'Alimentation',
    ),
    Expense(
      id: 'B3',
      description: 'Livre',
      amountMad: 20.0,
      date: DateTime(2026, 11, 3),
      category: 'Études',
    ),
  ];

  // ============================================================
  // TESTS : TOTAL
  // ============================================================

  group('StatsService - total', () {
    // Vérifie que toutes les dépenses sont additionnées correctement.
    test('calcule le montant total des dépenses', () {
      expect(StatsService.total(expenses), closeTo(150.0, 0.001));
    });

    // Vérifie le comportement lorsque aucune dépense n'existe.
    test('retourne 0.0 lorsque la liste est vide', () {
      expect(StatsService.total([]), closeTo(0.0, 0.001));
    });
  });

  // ============================================================
  // TESTS : TOTALS BY CATEGORY
  // ============================================================

  group('StatsService - totalsByCategory', () {
    // Vérifie le calcul du montant total pour chaque catégorie.
    test('calcule le montant total de chaque catégorie', () {
      final result = StatsService.totalsByCategory(expenses);

      expect(result['Transport'], closeTo(35.0, 0.001));
      expect(result['Alimentation'], closeTo(55.0, 0.001));
      expect(result['Études'], closeTo(60.0, 0.001));
    });

    // Vérifie que la somme des catégories correspond au total général.
    // C'est une règle importante pour garantir la cohérence des statistiques.
    test('la somme des catégories est égale au total général', () {
      final categoryTotals = StatsService.totalsByCategory(expenses);

      final categorySum = categoryTotals.values.fold(
        0.0,
        (sum, amount) => sum + amount,
      );

      expect(categorySum, closeTo(StatsService.total(expenses), 0.001));
    });

    // Vérifie qu'une liste vide produit une Map vide.
    test('retourne une Map vide lorsque la liste est vide', () {
      expect(StatsService.totalsByCategory([]), isEmpty);
    });
  });

  // ============================================================
  // TESTS : TOP CATEGORIES
  // ============================================================

  group('StatsService - topCategories', () {
    // Vérifie que les trois catégories les plus dépensières
    // sont retournées dans l'ordre décroissant.
    test('retourne les trois catégories les plus dépensières', () {
      final result = StatsService.topCategories(expenses, 3);

      expect(result.length, 3);

      expect(result[0].key, 'Études');
      expect(result[0].value, closeTo(60.0, 0.001));

      expect(result[1].key, 'Alimentation');
      expect(result[1].value, closeTo(55.0, 0.001));

      expect(result[2].key, 'Transport');
      expect(result[2].value, closeTo(35.0, 0.001));
    });

    // Vérifie qu'une valeur n égale à zéro ne retourne aucun résultat.
    test('retourne une liste vide lorsque n est égal à zéro', () {
      expect(StatsService.topCategories(expenses, 0), isEmpty);
    });

    // Vérifie que le nombre de résultats ne dépasse pas
    // le nombre de catégories réellement disponibles.
    test('ne dépasse pas le nombre de catégories disponibles', () {
      final result = StatsService.topCategories(expenses, 10);

      expect(result.length, 3);
    });
  });

  // ============================================================
  // TESTS : COMPARISON DE DEUX PERIODES
  // ============================================================

  group('StatsService - comparePeriods', () {
    // Vérifie les montants des deux périodes et les écarts calculés.
    test('compare correctement les dépenses de deux périodes', () {
      final result = StatsService.comparePeriods(periodA, periodB);

      final transport = result.firstWhere((row) => row.category == 'Transport');

      expect(transport.amountA, closeTo(100.0, 0.001));
      expect(transport.amountB, closeTo(120.0, 0.001));
      expect(transport.delta, closeTo(20.0, 0.001));
      expect(transport.deltaPct, closeTo(20.0, 0.001));

      final alimentation = result.firstWhere(
        (row) => row.category == 'Alimentation',
      );

      expect(alimentation.amountA, closeTo(50.0, 0.001));
      expect(alimentation.amountB, closeTo(30.0, 0.001));
      expect(alimentation.delta, closeTo(-20.0, 0.001));
      expect(alimentation.deltaPct, closeTo(-40.0, 0.001));
    });

    // Vérifie qu'une catégorie absente de la période A
    // possède un pourcentage null afin d'éviter une division par zéro.
    test('retourne null pour deltaPct lorsque amountA est égal à zéro', () {
      final result = StatsService.comparePeriods(periodA, periodB);

      final etudes = result.firstWhere((row) => row.category == 'Études');

      expect(etudes.amountA, closeTo(0.0, 0.001));
      expect(etudes.amountB, closeTo(20.0, 0.001));
      expect(etudes.delta, closeTo(20.0, 0.001));
      expect(etudes.deltaPct, isNull);
    });

    // Vérifie que la comparaison de deux listes vides
    // ne provoque pas d'erreur.
    test('retourne une liste vide lorsque les deux périodes sont vides', () {
      expect(StatsService.comparePeriods([], []), isEmpty);
    });
  });
}
