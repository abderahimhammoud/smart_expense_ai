import 'package:smart_expense_ai/photo_expense/ocr.dart';

final today = DateTime(2026, 12, 16);
OcrResult fixture(List<String> rows, {Map<int, double> heights = const {}}) =>
    OcrResult(
      [
        for (var i = 0; i < rows.length; i++)
          OcrLine(rows[i], 0, i * 60.0, 400, i * 60.0 + (heights[i] ?? 20)),
      ],
      400,
      rows.length * 60,
    );

final clean = fixture([
  'Marché Luna',
  '12/12/2026',
  'Pain 10,00',
  'Riz 29,50',
  'TOTAL TTC 39,50',
  'ESPECES 40,00',
  'RENDU 0,50',
]);
final totals = <String, double?>{
  'TOTAL 39,50|ESPECES 40,00|RENDU 0,50': 39.5,
  'HT 100,00|TVA 20,00|TTC 120,00': 120,
  'TOTAL TTC|39,50': 39.5,
  'Net à payer|MAD 45': 45,
  'TOTAL 1 250,00': 1250,
  'TOTAL 1\u00a0250,00': 1250,
  'TOTAL 1\u202f250,00': 1250,
  'TOTAL 1.250,00': 1250,
  'TOTAL 1,250.00': 1250,
  'TOTAL 3O,5O': 30.5,
  'T0TAL 45.00|CASH 50': 45,
  'TOTAL l5,BS': 15.85,
  'SOUS-TOTAL 99|REMISE 10|TOTAL 89': 89,
  'Luna|Pain 10|Riz 15': 15,
  'TOTAL 25,00 EUR': 25,
  r'TOTAL $25.00': 25,
  'Montant TTC 15 DHS': 15,
  'TOTAL A PAYER 42|CB 65': 42,
  'Grand total 15|Cash 20': 15,
  'AMOUNT DUE 50': 50,
  'Montant 45 MAD|Bénéficiaire : Vega': 45,
  'Paiement réussi|Marchand|Vega|Montant|35,60': 35.6,
  'Luna|Merci': null,
  '': null,
  'TOTAL 25|TOTAL 25': 25,
  'TOTAL|ESPECES 45': null,
  'NET A PAYER 19|CARTE 50': 19,
  'A PAYER 20|MONNAIE 30': 20,
  'ICE 123456789|TEL 0600000000|Riz 15': 15,
  'TOTAL 15|POINTS 80|ARTICLES 20': 15,
  'TOTAL 8|VERSE 45|TENDU 90': 8,
  List.filled(79, 'Pain 1,00').followedBy(['TOTAL 79']).join('|'): 79,
};
