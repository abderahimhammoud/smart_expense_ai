import 'package:flutter_test/flutter_test.dart';
import 'package:smart_expense_ai/utils/formatters.dart';

void main() {
  // Tests for formatMad()
  group('formatMad', () {
    test('formats an integer amount', () {
      expect(formatMad(25), '25,00 MAD');
    });

    test('formats a decimal amount', () {
      expect(formatMad(150.5), '150,50 MAD');
    });

    test('formats a zero amount', () {
      expect(formatMad(0), '0,00 MAD');
    });

    test('formats a negative amount', () {
      expect(formatMad(-200), '-200,00 MAD');
    });
  });

  // Tests for formatDate()
  group('formatDate', () {
    test('formats a normal date', () {
      expect(formatDate(DateTime(2026, 11, 3)), '03/11/2026');
    });

    test('adds leading zeros', () {
      expect(formatDate(DateTime(2026, 1, 5)), '05/01/2026');
    });
  });

  // Tests for monthKey()
  group('monthKey', () {
    test('returns the correct month key', () {
      expect(monthKey(DateTime(2026, 11, 3)), '2026-11');
    });

    test('adds a leading zero to the month', () {
      expect(monthKey(DateTime(2027, 1, 1)), '2027-01');
    });
  });

  // Tests for monthLabel()
  group('monthLabel', () {
    test('returns the French month label', () {
      expect(monthLabel('2026-11'), 'novembre 2026');
    });

    test('formats January correctly', () {
      expect(monthLabel('2027-01'), 'janvier 2027');
    });

    test('handles an invalid month', () {
      expect(monthLabel('2026-13'), '2026-13');
    });

    test('handles an invalid key', () {
      expect(monthLabel('invalid'), 'invalid');
    });
  });
}
