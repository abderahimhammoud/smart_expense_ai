
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_expense_ai/models/budget.dart';
import 'package:smart_expense_ai/providers/budget_provider.dart';
import 'package:smart_expense_ai/services/budget_calc.dart';

void main() {
  group('BudgetCalc Tests', () {
    test('0 dépense : statut ok', () {
      final result = BudgetCalc.calculate(
        limit: 1000,
        spent: 0,
      );

      expect(result.remaining, 1000);
      expect(result.ratio, 0);
      expect(result.status, BudgetStatus.ok);
    });

    test('50 % : statut ok', () {
      final result = BudgetCalc.calculate(
        limit: 1000,
        spent: 500,
      );

      expect(result.remaining, 500);
      expect(result.ratio, 0.5);
      expect(result.status, BudgetStatus.ok);
    });

    test('80 % : statut warning', () {
      final result = BudgetCalc.calculate(
        limit: 1000,
        spent: 800,
      );

      expect(result.remaining, 200);
      expect(result.ratio, 0.8);
      expect(result.status, BudgetStatus.warning);
    });

    test('100 % : statut warning', () {
      final result = BudgetCalc.calculate(
        limit: 1000,
        spent: 1000,
      );

      expect(result.remaining, 0);
      expect(result.ratio, 1);
      expect(result.status, BudgetStatus.warning);
    });

    test('110 % : statut exceeded', () {
      final result = BudgetCalc.calculate(
        limit: 1000,
        spent: 1100,
      );

      expect(result.remaining, -100);
      expect(result.ratio, 1.1);
      expect(result.status, BudgetStatus.exceeded);
    });

    test('Budget absent : statut none', () {
      final result = BudgetCalc.calculate(
        limit: null,
        spent: 0,
      );

      expect(result.limit, isNull);
      expect(result.remaining, isNull);
      expect(result.ratio, isNull);
      expect(result.status, BudgetStatus.none);
    });
  });

  group('BudgetProvider Tests', () {
    late BudgetProvider provider;

    setUp(() {
      provider = BudgetProvider(
        initial: [
          Budget(
            month: '2026-11',
            limitMad: 1000,
          ),
        ],
      );
    });

    test('infoFor retourne les bonnes informations', () {
      final info = provider.infoFor('2026-11', 500);

      expect(info.limit, 1000);
      expect(info.spent, 500);
      expect(info.remaining, 500);
      expect(info.status, BudgetStatus.ok);
    });

    test('Mois sans budget retourne none', () {
      final info = provider.infoFor('2026-12', 0);

      expect(info.status, BudgetStatus.none);
    });

    test('setLimit refuse une limite nulle', () {
      expect(
        () => provider.setLimit('2026-12', 0),
        throwsArgumentError,
      );
    });

    test('setLimit refuse une limite négative', () {
      expect(
        () => provider.setLimit('2026-12', -100),
        throwsArgumentError,
      );
    });

    test('setLimit ajoute un nouveau budget', () {
      provider.setLimit('2026-12', 2000);

      expect(provider.limitFor('2026-12'), 2000);
    });

    test('setLimit modifie un budget existant', () {
      provider.setLimit('2026-11', 1500);

      expect(provider.limitFor('2026-11'), 1500);
      expect(provider.all.length, 1);
    });
  });
}
