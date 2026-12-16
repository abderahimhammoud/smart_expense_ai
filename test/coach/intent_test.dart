import 'package:flutter_test/flutter_test.dart';
import 'package:smart_expense_ai/coach/intent.dart';

void main() {
  final matcher = CoachIntentMatcher();
  const examples = {
    Intent.howMuchToday: [
      'Combien puis-je dépenser aujourd’hui ?',
      'Budget du jour aujourdhui',
      'How much can I spend today?',
      'Daily allowance',
      'Tody?',
    ],
    Intent.canAfford: [
      '150 dh',
      'Puis-je me permettre 150,50 MAD ?',
      'Can I afford 150?',
      'Can I buy this for 120?',
      'aford 50',
    ],
    Intent.whereMoneyGoes: [
      'Où va mon argent ?',
      'Where does my money go?',
      'Top catégories',
    ],
    Intent.budgetStatus: [
      'État du budget',
      'budjet',
      'Budget status',
      'Remaining budget',
    ],
    Intent.tipsNow: [
      'Des conseils ?',
      'Tips please',
      'How to save?',
      'Des astuces',
    ],
    Intent.monthEndProjection: [
      'Prévision fin du mois',
      'Month end forecast',
      'Projection de fin de mois',
    ],
    Intent.unknown: ['bonjour', 'What time is it?'],
  };
  for (final entry in examples.entries) {
    for (final question in entry.value) {
      test(question, () => expect(matcher.match(question).intent, entry.key));
    }
  }
  test(
    'decimal comma',
    () => expect(matcher.match('150,50 MAD').amount, 150.5),
  );
  test('grouped', () => expect(matcher.match('1 250 dh').amount, 1250));
}
