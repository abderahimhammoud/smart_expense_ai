import 'package:flutter_test/flutter_test.dart';
import 'package:smart_expense_ai/utils/validators.dart';

void main() {
  group('validateAmount', () {
    test('rejects empty and missing values', () {
      expect(Validators.validateAmount(''), isNotNull);
      expect(Validators.validateAmount('   '), isNotNull);
      expect(Validators.validateAmount(null), isNotNull);
    });

    test('rejects zero and negative amounts', () {
      expect(
        Validators.validateAmount('0'),
        'Le montant doit être strictement positif',
      );
      expect(
        Validators.validateAmount('-5'),
        'Le montant doit être strictement positif',
      );
    });

    test('rejects non-numeric amounts', () {
      expect(
        Validators.validateAmount('abc'),
        'Veuillez saisir un montant valide',
      );
    });

    test('accepts a positive amount with a comma or a period', () {
      expect(Validators.validateAmount('12,5'), isNull);
      expect(Validators.validateAmount('12.5'), isNull);
    });

    test('accepts the maximum and rejects amounts above it', () {
      expect(Validators.validateAmount('100000'), isNull);
      expect(Validators.validateAmount('100000.01'), isNotNull);
    });

    test('rejects non-finite amounts', () {
      expect(Validators.validateAmount('NaN'), isNotNull);
      expect(Validators.validateAmount('Infinity'), isNotNull);
    });
  });

  group('validateDescription', () {
    test('rejects empty and whitespace-only descriptions', () {
      expect(Validators.validateDescription(''), isNotNull);
      expect(Validators.validateDescription('   '), isNotNull);
      expect(Validators.validateDescription(null), isNotNull);
    });

    test('accepts a non-empty description', () {
      expect(Validators.validateDescription('Courses'), isNull);
    });

    test('requires between 3 and 100 characters', () {
      expect(Validators.validateDescription('ab'), isNotNull);
      expect(Validators.validateDescription('a' * 3), isNull);
      expect(Validators.validateDescription('a' * 100), isNull);
      expect(Validators.validateDescription('a' * 101), isNotNull);
    });
  });

  group('validateDate', () {
    test('rejects a missing date', () {
      expect(Validators.validateDate(null), isNotNull);
    });

    test('accepts today and rejects a future date', () {
      final today = DateTime.now();
      expect(Validators.validateDate(today), isNull);
      expect(
        Validators.validateDate(today.add(const Duration(days: 1))),
        isNotNull,
      );
    });
  });
}
