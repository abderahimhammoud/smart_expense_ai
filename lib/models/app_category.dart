import 'expense.dart';

class AppCategory {
  static const List<String> names = [
    'Transport',
    'Alimentation',
    'Études',
    'Logement',
    'Loisirs',
    'Santé',
    'Communication',
    'Autres',
  ];

  // Rank once per form so categories don't move under the user's finger.
  static List<String> byUsage(Iterable<Expense> history) {
    final counts = <String, int>{};
    final latest = <String, DateTime>{};
    for (final expense in history) {
      final name = expense.category;
      if (!names.contains(name) || name == 'Autres') continue;
      counts[name] = (counts[name] ?? 0) + 1;
      if (latest[name] == null || expense.date.isAfter(latest[name]!)) {
        latest[name] = expense.date;
      }
    }
    return [...names]..sort((a, b) {
      final frequency = (counts[b] ?? 0).compareTo(counts[a] ?? 0);
      if (frequency != 0) return frequency;
      if (latest.containsKey(a)) {
        final recency = latest[b]!.compareTo(latest[a]!);
        if (recency != 0) return recency;
      }
      return names.indexOf(a).compareTo(names.indexOf(b));
    });
  }
}
