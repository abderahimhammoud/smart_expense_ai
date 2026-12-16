import 'package:flutter_test/flutter_test.dart';
import 'package:smart_expense_ai/photo_expense/ocr.dart';
import 'package:smart_expense_ai/photo_expense/extraction.dart';

import 'fixtures/photo_expense_fixtures.dart';

void main() {
  final parser = ReceiptExtractor();
  test('currency letters inside shop names', () {
    expect(
      parser.extract(fixture(['FLEUR BLEUE', 'TOTAL 50 DH']), today).currency,
      'MAD',
    );
  });
  ExtractionResult scan(String s) =>
      parser.extract(fixture(s.split('|')), today);
  for (final e in totals.entries) {
    test(
      'total case ${totals.keys.toList().indexOf(e.key)}',
      () => expect(scan(e.key).amount, e.value, reason: e.key),
    );
  }
  for (final s in [
    '12/11/2026',
    '12-11-26',
    '12.11.2026',
    '2026-11-12',
    '12 nov 2026',
    '12 November 2026',
  ]) {
    test(s, () => expect(scan(s).date, DateTime(2026, 11, 12)));
  }
  for (final s in ['12/12/2024', '19/12/2026', '31/11/2026']) {
    test(s, () {
      expect(scan(s).date, today);
      expect(scan(s).notes.first, contains('Date'));
    });
  }
  test(
    'geometry',
    () => expect(
      const OcrResult(
        [OcrLine('45', 100, 5, 150, 25), OcrLine('TOTAL', 0, 0, 80, 20)],
        200,
        40,
      ).rows.single.text,
      'TOTAL 45',
    ),
  );
  test(
    'merchant',
    () => expect(
      scan('ICE 123|IF 456|RC 234|TÉL 789|LUNA MARKET').merchant,
      'Luna Market',
    ),
  );
  test('price tag', () {
    final r = parser.extract(
      fixture(['Casque audio', '399 DH', '299,00 DH'], heights: {2: 45}),
      today,
    );
    expect(r.description, 'Casque audio');
    expect(r.amount, 299);
    expect(r.notes.join(), contains('399'));
  });
  test(
    'payment',
    () => expect(
      scan('Paiement réussi|Marchand|Vega|Montant|35,60').merchant,
      'Vega',
    ),
  );
  test('currencies', () {
    expect(scan('TOTAL €25').currency, 'EUR');
    expect(scan('TOTAL 25 USD').currency, 'USD');
  });
  test('confidence', () {
    expect(parser.extract(clean, today).confidence, 1);
    expect(scan('Luna|Pain 10|Riz 15').confidence, lessThan(.8));
    expect(scan('Luna|TOTAL 10|TOTAL 15').confidence, lessThanOrEqualTo(.55));
  });
}
