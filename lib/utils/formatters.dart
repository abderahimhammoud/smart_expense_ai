// Formats an amount in Moroccan dirhams.
String formatMad(double amount) {
  return '${amount.toStringAsFixed(2).replaceAll('.', ',')} MAD';
}

// Formats a date as dd/MM/yyyy.
String formatDate(DateTime date) {
  final day = date.day.toString().padLeft(2, '0');
  final month = date.month.toString().padLeft(2, '0');
  final year = date.year.toString().padLeft(4, '0');

  return '$day/$month/$year';
}

// Returns a month key in yyyy-MM format.
String monthKey(DateTime date) {
  final year = date.year.toString().padLeft(4, '0');
  final month = date.month.toString().padLeft(2, '0');

  return '$year-$month';
}

// French month names.
const List<String> _monthNames = [
  'janvier',
  'février',
  'mars',
  'avril',
  'mai',
  'juin',
  'juillet',
  'août',
  'septembre',
  'octobre',
  'novembre',
  'décembre',
];

// Converts a month key into a readable French label.
String monthLabel(String key) {
  final parts = key.split('-');

  if (parts.length != 2) {
    return key;
  }

  final year = int.tryParse(parts[0]);
  final month = int.tryParse(parts[1]);

  if (year == null || month == null || month < 1 || month > 12) {
    return key;
  }

  return '${_monthNames[month - 1]} $year';
}
