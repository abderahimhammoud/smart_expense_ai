
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_expense_ai/models/expense.dart';

void main() {
  group('Expense model tests', () {
    test('toJson and fromJson should preserve Expense data', () {
      // Arrange : créer une dépense
      final expense = Expense(
        id: 'expense-001',
        description: 'Taxi vers ENIAD',
        amountMad: 25.0,
        date: DateTime(2026, 12, 7),
        category: 'Transport',
      );

      // Act : convertir en JSON puis reconstruire
      final json = expense.toJson();
      final restoredExpense = Expense.fromJson(json);

      // Assert : vérifier l'égalité
      expect(restoredExpense, equals(expense));
    });
  });
}
