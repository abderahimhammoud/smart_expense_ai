import 'package:flutter_test/flutter_test.dart';

import 'package:smart_expense_ai/models/category_rule.dart';
import 'package:smart_expense_ai/services/classifier_service.dart';

void main() {
  group('Normalize Tests', () {
    test('Supprimer les accents', () {
      expect(normalize('Café'), 'cafe');
    });

    test('Convertir en minuscules', () {
      expect(normalize('BUS'), 'bus');
    });

    test('Remplacer la ponctuation et les espaces', () {
      expect(normalize('  TAXI!!!   Oujda  '), 'taxi oujda');
    });
  });

  group('Classifier Tests', () {
    final rules = [
      const CategoryRule(keyword: 'bus', category: 'Transport'),
      const CategoryRule(keyword: 'taxi', category: 'Transport'),
      const CategoryRule(keyword: 'grand taxi', category: 'Transport'),
      const CategoryRule(keyword: 'restaurant', category: 'Alimentation'),
      const CategoryRule(keyword: 'livre', category: 'Études'),
    ];

    test('Bus vers ENIAD donne Transport', () {
      final result = classify('Bus vers ENIAD', rules);

      expect(result.category, 'Transport');
      expect(result.matchedKeyword, 'bus');
      expect(result.isSimulation, true);
    });

    test('Grand taxi : la correspondance la plus longue gagne', () {
      final result = classify('Grand taxi vers Oujda', rules);

      expect(result.category, 'Transport');
      expect(result.matchedKeyword, 'grand taxi');
      expect(result.allMatches, contains('taxi'));
      expect(result.allMatches, contains('grand taxi'));
    });

    test('Une description inconnue donne Autres', () {
      final result = classify('xyz', rules);

      expect(result.category, 'Autres');
      expect(result.matchedKeyword, isNull);
      expect(result.allMatches, isEmpty);
    });

    test('Une règle utilisateur est prioritaire à longueur égale', () {
      final userRules = [
        const CategoryRule(keyword: 'taxi', category: 'Loisirs', isUser: true),
        const CategoryRule(keyword: 'taxi', category: 'Transport'),
      ];

      final result = classify('Taxi', userRules);

      expect(result.category, 'Loisirs');
      expect(result.isUserRule, true);
    });

    test('Le mot abus ne doit pas correspondre à bus', () {
      final result = classify('abus', rules);

      expect(result.category, 'Autres');
      expect(result.matchedKeyword, isNull);
    });

    test('Les accents et la casse sont ignorés', () {
      final result = classify('RESTAURANT à Oujda', rules);

      expect(result.category, 'Alimentation');
      expect(result.matchedKeyword, 'restaurant');
    });

    test('allMatches contient toutes les correspondances', () {
      final result = classify('Grand taxi', rules);

      expect(result.allMatches, containsAll(['taxi', 'grand taxi']));
    });
  });
}
