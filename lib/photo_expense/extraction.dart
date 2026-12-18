import 'package:smart_expense_ai/photo_expense/ocr.dart';

enum DocumentType { receipt, priceTag, paymentScreenshot, unknown }

typedef Candidate = ({double amount, double score});

class ExtractionResult {
  const ExtractionResult(
    this.documentType,
    this.amount,
    this.currency,
    this.merchant,
    this.description,
    this.date,
    this.confidence,
    this.notes,
    this.candidates,
    this.items,
  );
  String get classificationText {
    final longest = items.toList()
      ..sort((a, b) => b.length.compareTo(a.length));
    return [merchant ?? description ?? '', ...longest.take(3)].join(' ');
  }

  bool get ambiguous => notes.contains('Plusieurs montants possibles.');
  bool get dateDetected => !notes.any((n) => n.startsWith('Date absente'));
  final DocumentType documentType;
  final double? amount;
  final String currency;
  final String? merchant, description;
  final DateTime date;
  final double confidence;
  final List<String> notes, items;
  final List<Candidate> candidates;
}

String fold(String s) {
  var t = s.toUpperCase();
  for (final e in {
    '[ÉÈÊË]': 'E',
    '[ÀÂÄ]': 'A',
    '[ÙÛÜ]': 'U',
    '[ÔÖ]': 'O',
    '[ÎÏ]': 'I',
    'Ç': 'C',
    'T0TAL': 'TOTAL',
  }.entries) {
    t = t.replaceAll(RegExp(e.key), e.value);
  }
  return t.replaceAll(RegExp(r'\s+'), ' ').trim();
}

final _money = RegExp(
  r'(?<![A-Z])(?:MAD|DHS?|EUR|USD)(?![A-Z])|€|\$',
  caseSensitive: false,
);

class AmountNormalizer {
  static final _number = RegExp(
    r'(?<![\w/:\-])(?:[0-9OlISB]{1,3}(?:[ .,][0-9OlISB]{3})+|[0-9OlISB]+)(?:[.,][0-9OlISB]{1,2})?(?![\w/:\-])',
  );
  static Iterable<double> numbers(String text) sync* {
    final clean = text
        .replaceAll(_money, ' ')
        .replaceAll(RegExp(r'[\u00a0\u202f]'), ' ');
    for (final match in _number.allMatches(clean)) {
      var s = match[0]!;
      if (!RegExp('[0-9]').hasMatch(s)) continue;
      for (final e in {
        'O': '0',
        'l': '1',
        'I': '1',
        'S': '5',
        'B': '8',
      }.entries) {
        s = s.replaceAll(e.key, e.value);
      }
      final decimal = RegExp(r'[.,]\d{1,2}$').firstMatch(s);
      final value = double.tryParse(s.replaceAll(RegExp(r'[ .,]'), ''));
      if (value != null && value.isFinite) {
        yield value /
            (decimal == null
                ? 1
                : decimal[0]!.length == 2
                ? 10
                : 100);
      }
    }
  }

  static double? parse(String s) => numbers(s).lastOrNull;
}

final _labels = [
  'NET A PAYER',
  'TOTAL A PAYER',
  'TOTAL TTC',
  'MONTANT TTC',
  'TOTAL',
  'MONTANT',
  'A PAYER',
  'GRAND TOTAL',
  'AMOUNT DUE',
  'TTC',
];
int _label(String s) {
  if (s.contains('GRAND TOTAL')) return 7;
  return _labels.indexWhere((l) => RegExp('\\b$l\\b').hasMatch(s));
}

final _skip = RegExp(
  r'\b(ESPECES?|CASH|RENDU|MONNAIE|VERSE|TENDU|CB|CARTE|TVA|HT|SOUS[ -]?TOTAL|REMISE|POINTS?|ARTICLES?|TEL|TELEPHONE|ICE|IF|RC|TP|PATENTE|CNSS|ID|REF|REFERENCE|ADRESSE|WWW|MERCI|FACTURE|TICKET)\b|^N[°º]|(?:\d[ -]?){9,}',
);
final _date = RegExp(
  r'\b(?:(\d{4})-(\d{1,2})-(\d{1,2})|(\d{1,2})[./ -](\d{1,2}|[A-Z]{3,})\.?[./ -](\d{4}|\d{2}))\b',
);
final _payment = RegExp(
  r'\b(PAIEMENT REUSSI|BENEFICIAIRE|MARCHAND|MERCHANT|TO|AMOUNT|MONTANT)\b',
);

class DocumentClassifier {
  static DocumentType classify(List<OcrLine> rows) {
    final s = fold(rows.map((r) => r.text).join(' '));
    if (RegExp(r'\b(TOTAL|TTC|TVA|ESPECES|AMOUNT DUE|A PAYER)\b').hasMatch(s)) {
      return DocumentType.receipt;
    }
    if (_payment.hasMatch(s)) return DocumentType.paymentScreenshot;
    if (rows.length <= 5 &&
        _money.hasMatch(s) &&
        rows.any((r) => AmountNormalizer.parse(r.text) != null)) {
      return DocumentType.priceTag;
    }
    return rows.length >= 3 ? DocumentType.receipt : DocumentType.unknown;
  }
}

DateTime? _readDate(List<String> rows, DateTime today) {
  const months = [
    'JAN',
    'FEV FEB',
    'MAR',
    'AVR APR',
    'MAI MAY',
    'JUI JUN',
    'JUL',
    'AOU AUG',
    'SEP',
    'OCT',
    'NOV',
    'DEC',
  ];
  for (final row in rows) {
    final m = _date.firstMatch(row);
    if (m == null) continue;
    final token = m[2] ?? m[5]!;
    final month =
        int.tryParse(token) ??
        (token.startsWith('JUIL')
            ? 7
            : months.indexWhere((v) => v.contains(token.substring(0, 3))) + 1);
    final day = int.parse(m[3] ?? m[4]!);
    var year = int.parse(m[1] ?? m[6]!);
    if (year < 100) year += 2000;
    final d = DateTime(year, month, day);
    if (d.day == day &&
        d.month == month &&
        !d.isAfter(DateTime(today.year, today.month, today.day + 1)) &&
        !d.isBefore(DateTime(today.year, today.month, today.day - 400))) {
      return d;
    }
  }
  return null;
}

String _title(String s) => s
    .toLowerCase()
    .replaceAllMapped(RegExp(r'(^|\s)\S'), (m) => m[0]!.toUpperCase())
    .trim();
String? _merchant(List<String> rows) {
  for (final s in rows.take(6)) {
    if (_skip.hasMatch(s) ||
        _date.hasMatch(s) ||
        _label(s) >= 0 ||
        AmountNormalizer.parse(s) != null ||
        !RegExp('[A-Z].*[A-Z].*[A-Z]').hasMatch(s)) {
      continue;
    }
    return _title(s.replaceAll(RegExp('[^A-Z0-9 &-]'), ' ').trim());
  }
  return null;
}

class PriceTagExtractor {
  static int? choose(List<OcrLine> rows, List<int> prices) {
    final nearby = prices
        .where(
          (i) => [i - 1, i, i + 1].any(
            (j) => j >= 0 && j < rows.length && _money.hasMatch(rows[j].text),
          ),
        )
        .toList();
    nearby.sort((a, b) => rows[b].height.compareTo(rows[a].height));
    return nearby.firstOrNull;
  }
}

class PaymentScreenshotExtractor {
  static String? merchant(List<String> rows) {
    for (var i = 0; i < rows.length; i++) {
      final m = RegExp(r'^(?:MARCHAND|BENEFICIAIRE|MERCHANT|TO)\b[\s:–-]*(.*)')
          .firstMatch(rows[i]);
      if (m != null) {
        final name = m[1]!.isEmpty && i + 1 < rows.length ? rows[i + 1] : m[1]!;
        if (name.isNotEmpty && _label(name) < 0) return _title(name);
      }
    }
    return null;
  }
}

class ReceiptExtractor {
  ExtractionResult extract(OcrResult input, DateTime now) {
    final rows = input.rows;
    final type = DocumentClassifier.classify(rows);
    final labels = rows.map((r) => fold(r.text)).toList();
    final notes = <String>[], items = <String>[];
    final today = DateTime(now.year, now.month, now.day);
    final date = _readDate(labels, today);
    if (date == null) {
      notes.add('Date absente ou invalide, date du jour utilisée.');
    }
    final other = RegExp(
      r'\b(GBP|CHF|CAD|AUD|JPY|CNY|AED|SAR|TND|DZD|EGP|INR|TRY|QAR|KWD|XOF|XAF)\b|£|¥|₹',
    ).firstMatch(labels.join(' '))?[0];
    final marks = _money
        .allMatches(labels.join(' '))
        .map(
          (match) => switch (match[0]) {
            'EUR' || '€' => 'EUR',
            'USD' || r'$' => 'USD',
            _ => 'MAD',
          },
        )
        .toSet();
    final mixed = marks.length > 1;
    final currency = other ?? (mixed ? '?' : marks.firstOrNull ?? 'MAD');
    if (mixed || other != null) {
      notes.add(
        mixed
            ? 'Plusieurs devises. Saisissez le montant en MAD.'
            : 'Devise non convertie. Saisissez le montant en MAD.',
      );
    } else if (marks.isEmpty) {
      notes.add('Devise non détectée. Vérifiez le montant en MAD.');
    }
    final tag = type == DocumentType.priceTag;
    final payment = type == DocumentType.paymentScreenshot;
    final merchant = payment
        ? PaymentScreenshotExtractor.merchant(labels)
        : tag
        ? null
        : _merchant(labels);
    String? description;
    final prices = <int, double>{}, keywords = <int, int>{};
    double? ht, tax;
    for (var i = 0; i < rows.length; i++) {
      final s = labels[i];
      final amount = AmountNormalizer.parse(rows[i].text);
      if (RegExp(r'\bHT\b').hasMatch(s)) ht = amount;
      if (RegExp(r'\bTVA\b').hasMatch(s)) tax = amount;
      if (_skip.hasMatch(s) ||
          _date.hasMatch(s) ||
          RegExp(r'\d:\d').hasMatch(s)) {
        continue;
      }
      final priority = payment
          ? (RegExp(r'\b(MONTANT|AMOUNT)\b').hasMatch(s) ? 0 : -1)
          : _label(s);
      if (priority >= 0) keywords[i] = priority;
      if (amount != null) prices[i] = amount;
    }
    final candidates = <Candidate>[];
    var consistent = false;
    if (tag) {
      final best = PriceTagExtractor.choose(rows, prices.keys.toList());
      if (best != null) {
        final names =
            rows
                .take(best)
                .where((r) => AmountNormalizer.parse(r.text) == null)
                .map((r) => r.text)
                .toList()
              ..sort((a, b) => b.length.compareTo(a.length));
        description = names.firstOrNull;
        for (final i in prices.keys) {
          candidates.add((
            amount: prices[i]!,
            score: i == best
                ? 1.0
                : (rows[i].height / rows[best].height).clamp(0.0, .999),
          ));
          if (i != best) notes.add('Autre prix : ${prices[i]}');
        }
        candidates.sort((a, b) => b.score.compareTo(a.score));
      }
    } else {
      var sum = 0.0;
      for (final e in prices.entries) {
        if (keywords.containsKey(e.key) ||
            keywords.containsKey(e.key - 1) && !prices.containsKey(e.key - 1)) {
          continue;
        }
        if (RegExp(r'[0-9OISBL](?:\s*(?:MAD|DHS?|EUR|USD|€|\$))?$')
                .hasMatch(labels[e.key]) &&
            RegExp('[A-Z]{2}').hasMatch(labels[e.key])) {
          items.add(rows[e.key].text);
          sum += e.value;
        }
      }
      bool matches(double n) =>
          (items.isNotEmpty && (sum - n).abs() <= .050001) ||
          (ht != null && tax != null && (ht + tax - n).abs() <= .050001);
      for (final e in keywords.entries) {
        final n =
            prices[e.key] ??
            (keywords.containsKey(e.key + 1) ? null : prices[e.key + 1]);
        if (n == null) continue;
        final low = rows[e.key].centerY >= .4 * input.imageHeight;
        final repeated = prices.values.where((v) => v == n).length > 1;
        candidates.add((
          amount: n,
          score:
              1 -
              e.value * .009 +
              (low ? 0.03 : 0) +
              (repeated ? 0.04 : 0) +
              (matches(n) ? 0.30 : 0),
        ));
      }
      if (keywords.isEmpty) {
        for (final n in prices.values) {
          candidates.add((amount: n, score: n));
        }
      }
      candidates.sort((a, b) => b.score.compareTo(a.score));
      if (candidates.isNotEmpty && keywords.isNotEmpty) {
        consistent = matches(candidates.first.amount);
      }
    }
    final best = candidates.firstOrNull;
    final ambiguous =
        best != null &&
        candidates.any(
          (c) => c.amount != best.amount && best.score - c.score <= .050001,
        );
    if (ambiguous ||
        (keywords.isEmpty && !tag && prices.values.toSet().length > 1)) {
      notes.add('Plusieurs montants possibles.');
    }
    if (best == null) notes.add('Montant introuvable.');
    var confidence = best == null
        ? 0.0
        : (keywords.isNotEmpty ? 0.35 : 0.0) +
              (consistent ? 0.30 : 0.0) +
              (!ambiguous ? 0.15 : 0.0) +
              (date != null ? 0.05 : 0.0) +
              (merchant != null ? 0.05 : 0.0) +
              (rows.length >= 5 ? 0.10 : 0.0);
    confidence = double.parse(confidence.toStringAsFixed(2))
        .clamp(0.0, ambiguous ? 0.55 : 1.0);
    return ExtractionResult(
      type,
      best?.amount,
      currency,
      merchant,
      description,
      date ?? today,
      confidence,
      notes,
      candidates,
      items,
    );
  }
}
