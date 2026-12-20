final _digits = RegExp('[٠-٩۰-۹]');

String normalizeDigits(String value) => value.replaceAllMapped(
  _digits,
  (match) => (match[0]!.codeUnitAt(0) % 16).toString(),
);

const _fold = {
  'é': 'e',
  'è': 'e',
  'ê': 'e',
  'ë': 'e',
  'à': 'a',
  'â': 'a',
  'ä': 'a',
  'î': 'i',
  'ï': 'i',
  'ô': 'o',
  'ö': 'o',
  'ù': 'u',
  'û': 'u',
  'ü': 'u',
  'ç': 'c',
  'أ': 'ا',
  'إ': 'ا',
  'آ': 'ا',
  '’': "'",
};
final _marks = RegExp('[${_fold.keys.join()}ً-ْـ]');

String normalizeSearch(String text) => text
    .trim()
    .toLowerCase()
    .replaceAllMapped(_marks, (match) => _fold[match[0]] ?? '');
