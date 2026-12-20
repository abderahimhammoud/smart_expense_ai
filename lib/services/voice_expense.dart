import '../data/default_rules.dart';
import '../models/category_rule.dart';
import 'classifier_service.dart';
import '../utils/validators.dart';

class VoiceExpense {
  const VoiceExpense(this.amount, this.note, this.category, this.date);

  final String? amount;
  final String note;
  final String? category;
  final DateTime? date;

  static final _yesterday = RegExp(
    r'\b(?:hier|yesterday)\b|أمس|امس|البارح',
    caseSensitive: false,
  );
  static final _today = RegExp(
    r"\b(?:aujourd['’ ]?hui|today)\b|اليوم",
    caseSensitive: false,
  );
  static final _money = RegExp(
    r'(\d+(?:[.,]\d+)?)(?:\s*(?:dirhams?\b|dhs?\b|mad\b|دراهم|درهما?|د\.م\.?))?',
    caseSensitive: false,
  );
  static final _foreign = RegExp(
    r'[$€£]|\b(?:euros?|dollars?|usd|eur|gbp|centimes?|cents?)\b|دولار|يورو|سنتيم',
    caseSensitive: false,
  );

  /// Keep uncertain amounts blank for manual review. Never save from speech.
  static VoiceExpense parse(
    String speech, {
    required DateTime now,
    List<CategoryRule> rules = defaultRules,
  }) {
    var text = speech
        .trim()
        .replaceAllMapped(
          RegExp('[٠-٩۰-۹]'),
          (m) => (m[0]!.codeUnitAt(0) & 15).toString(),
        )
        .replaceAll('٫', '.')
        .replaceAll(RegExp(r'\s+'), ' ');
    final yesterday = _yesterday.hasMatch(text);
    final today = _today.hasMatch(text);
    final date = yesterday || today
        ? DateTime(now.year, now.month, now.day - (yesterday ? 1 : 0))
        : null;
    text = text.replaceAll(_yesterday, ' ').replaceAll(_today, ' ').trim();
    if (!text.contains(RegExp(r'\d'))) text = _spokenNumber(text);
    final matches = _money.allMatches(text).toList();
    String? amount;
    if (matches.length == 1 &&
        !_foreign.hasMatch(text) &&
        !RegExp(
          r'[-−]\s*\d|\b(?:minus|moins)\b|ناقص',
          caseSensitive: false,
        ).hasMatch(text)) {
      final match = matches.single;
      final value = match[1]!;
      if (Validators.validateAmount(value) == null &&
          RegExp(r'^\d+(?:[.,]\d{1,2})?$').hasMatch(value)) {
        amount = value;
        text = text.replaceRange(match.start, match.end, ' ');
      }
    }
    final note = text
        .replaceAll(
          RegExp(
            r"^(?:j['’]ai (?:payé|dépensé)|i (?:spent|paid)|دفعـ?ت|صرفت)\s*",
            caseSensitive: false,
          ),
          '',
        )
        .replaceAll(RegExp(r'^[\s,.،:]+|[\s,.،:]+$'), '')
        .replaceFirst(
          RegExp(
            r'^(?:(?:pour|for|on|en|at|على|في)\s+)?(?:(?:le|la|un|une|a|the)\s+)?',
            caseSensitive: false,
          ),
          '',
        )
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    final result = classify(note, rules);
    String? category = result.matchedKeyword == null ? null : result.category;
    if (category == null) {
      for (final entry in _keywords.entries) {
        if (entry.value.hasMatch(note.toLowerCase())) {
          category = entry.key;
          break;
        }
      }
    }
    return VoiceExpense(amount, note, category, date);
  }

  static final _keywords = {
    'Transport': RegExp(
      r'\b(?:cab|fuel|gas|transport)\b|طاكسي|تاكسي|حافلة|قطار|بنزين|نقل',
    ),
    'Alimentation': RegExp(
      r'\b(?:coffee|lunch|food|dinner|breakfast|groceries|bread)\b|قهوة|مطعم|غداء|خبز|عشاء|أكل',
    ),
    'Santé': RegExp(r'\b(?:pharmacy|doctor|medicine)\b|صيدلية|طبيب|دواء'),
    'Logement': RegExp(r'\b(?:rent|electricity)\b|إيجار|كراء|كهرباء'),
    'Études': RegExp(r'\b(?:school|books?)\b|مدرسة|كتب'),
    'Loisirs': RegExp(r'\b(?:movies?|gym)\b|سينما|رياضة'),
    'Communication': RegExp(r'\b(?:phone|mobile)\b|هاتف|إنترنت'),
  };

  // Android sometimes returns number words instead of digits for small sums.
  static String _spokenNumber(String text) {
    if (RegExp(
      r'\b(?:hundred|thousand|mille|cents|moins|minus)\b',
      caseSensitive: false,
    ).hasMatch(text)) {
      return text;
    }
    final original = text.replaceAll('-', ' ').split(' ');
    final tokens = original
        .map((word) => word.toLowerCase().replaceAll(RegExp(r'[,.،]'), ''))
        .toList();
    var found = false;
    for (var i = 0; i < tokens.length; i++) {
      final value = _numbers[tokens[i]];
      if (value == null) continue;
      if (tokens[i] == 'un' &&
          (i + 1 >= tokens.length || !tokens[i + 1].startsWith('dirham'))) {
        continue;
      }
      if (found) return text;
      found = true;
      var end = i;
      var total = value;
      if (value < 10 &&
          i + 1 < tokens.length &&
          tokens[i + 1].startsWith('و')) {
        final tens = _numbers[tokens[i + 1].substring(1)];
        if (tens == null || tens < 20 || tens >= 100) return text;
        total += tens;
        end++;
      } else if (value >= 20 && value % 10 == 0 && i + 1 < tokens.length) {
        final next = i + (tokens[i + 1] == 'et' ? 2 : 1);
        final unit = next < tokens.length ? _numbers[tokens[next]] : null;
        if (unit != null && unit < 10) {
          total += unit;
          end = next;
        }
      }
      original[i] = '$total';
      for (var j = i + 1; j <= end; j++) {
        original[j] = '';
      }
      i = end;
    }
    return found ? original.join(' ') : text;
  }

  static const _numbers = {
    'un': 1,
    'deux': 2,
    'trois': 3,
    'quatre': 4,
    'cinq': 5,
    'six': 6,
    'sept': 7,
    'huit': 8,
    'neuf': 9,
    'dix': 10,
    'onze': 11,
    'douze': 12,
    'treize': 13,
    'quatorze': 14,
    'quinze': 15,
    'seize': 16,
    'vingt': 20,
    'trente': 30,
    'quarante': 40,
    'cinquante': 50,
    'soixante': 60,
    'cent': 100,
    'one': 1,
    'two': 2,
    'three': 3,
    'four': 4,
    'five': 5,
    'seven': 7,
    'eight': 8,
    'nine': 9,
    'ten': 10,
    'eleven': 11,
    'twelve': 12,
    'thirteen': 13,
    'fourteen': 14,
    'fifteen': 15,
    'sixteen': 16,
    'seventeen': 17,
    'eighteen': 18,
    'nineteen': 19,
    'twenty': 20,
    'thirty': 30,
    'forty': 40,
    'fifty': 50,
    'sixty': 60,
    'seventy': 70,
    'eighty': 80,
    'ninety': 90,
    'واحد': 1,
    'اثنين': 2,
    'ثلاثة': 3,
    'أربعة': 4,
    'خمسة': 5,
    'ستة': 6,
    'سبعة': 7,
    'ثمانية': 8,
    'تسعة': 9,
    'عشرة': 10,
    'عشرين': 20,
    'عشرون': 20,
    'ثلاثين': 30,
    'أربعين': 40,
    'خمسين': 50,
    'ستين': 60,
    'سبعين': 70,
    'ثمانين': 80,
    'تسعين': 90,
    'مائة': 100,
  };
}
