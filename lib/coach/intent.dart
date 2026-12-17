import 'package:smart_expense_ai/services/classifier_service.dart';

enum Intent {
  howMuchToday,
  canAfford,
  whereMoneyGoes,
  budgetStatus,
  tipsNow,
  monthEndProjection,
  unknown,
}

typedef MatchResult = ({Intent intent, double? amount});

class CoachIntentMatcher {
  static const examples = [
    'Combien puis-je dépenser aujourd’hui ?',
    'Puis-je me permettre 150 MAD ?',
    'Où va mon argent ?',
    'État du budget',
    'Des conseils ?',
    'Projection de fin de mois',
  ];
  static const words = {
    Intent.monthEndProjection: [
      'projection',
      'prevision',
      'fin de mois',
      'fin du mois',
      'month end',
      'end of month',
      'end of the month',
      'forecast',
      'projction',
    ],
    Intent.whereMoneyGoes: [
      'argent',
      'money go',
      'categorie',
      'categories',
      'category',
      'ou depense',
      'ou part',
      'where',
      'most',
      'repartition',
    ],
    Intent.tipsNow: [
      'conseil',
      'conseils',
      'conseilss',
      'astuce',
      'astuces',
      'economiser',
      'reduire',
      'tips',
      'tip',
      'save',
      'advice',
      'cut back',
    ],
    Intent.howMuchToday: [
      'combien',
      'aujourd hui',
      'aujourdhui',
      'auj',
      'today',
      'tody',
      'how much',
      'daily',
      'par jour',
    ],
    Intent.budgetStatus: [
      'budget',
      'budjet',
      'reste',
      'restant',
      'status',
      'remaining',
      'left',
      'depassement',
    ],
    Intent.canAfford: [
      'permettre',
      'acheter',
      'achat',
      'afford',
      'buy',
      'cout',
      'aford',
      'puis je payer',
    ],
  };
  static final number = RegExp(r'\d+(?:[ \u00a0\u202f]\d{3})*(?:[.,]\d{1,2})?');
  MatchResult match(String input) {
    final raw = number.firstMatch(input)?.group(0);
    final amount = double.tryParse(
      raw?.replaceAll(RegExp(r'\s'), '').replaceAll(',', '.') ?? '',
    );
    final s = ' ${normalize(input)} ';
    if (amount != null &&
        amount.isFinite &&
        amount > 0 &&
        RegExp(
          r'\b(mad|dh|dhs|dirhams?|permettre|acheter|afford|aford|buy|payer|spend|depenser|puis je|can i)\b',
        ).hasMatch(s)) {
      return (intent: Intent.canAfford, amount: amount);
    }
    var intent = Intent.unknown;
    var best = 0;
    for (final entry in words.entries) {
      final score = entry.value
          .where((w) => s.contains(' $w '))
          .fold<int>(0, (total, w) => total + w.split(' ').length);
      if (score > best) {
        best = score;
        intent = entry.key;
      }
    }
    return (intent: intent, amount: null);
  }
}
