import 'models.dart';
import 'wallet_templates.dart';

class ParseResult {
  const ParseResult.ignored(this.reason) : event = null;
  const ParseResult.found(this.event) : reason = null;
  final String? reason;
  final PaymentEvent? event;
}

class WalletNotificationParser {
  static final _spaces = RegExp(r'[\s\u00a0\u202f]+');
  static final _ignore = {
    'otp': RegExp(
      r'\b(otp|verification|vérification|one[- ]time|code|passcode|confirmation|pin|authentification|password)\b',
    ),
    'balance': RegExp(r'\b(balance|solde)\b'),
    'promo': RegExp(
      r'%|\b(promo(?:tion)?|offre|discount|cashback|réduction)\b',
    ),
    'failed': RegExp(
      r'\b(failed|declined|refusé[e]?|échec|pending|annulé[e]?|cancelled|unsuccessful)\b',
    ),
  };
  ParseResult parse(RawNotification raw) {
    final parts = [raw.title, raw.bigText, raw.text]
        .map((s) => s.replaceAll(_spaces, ' ').trim())
        .where((s) => s.isNotEmpty)
        .toSet();
    final all = parts.join(' ').toLowerCase();
    for (final entry in _ignore.entries) {
      if (entry.value.hasMatch(all)) return ParseResult.ignored(entry.key);
    }
    final type =
        RegExp(r'\b(remboursement|refund(?:ed)?|reversed)\b').hasMatch(all)
        ? PaymentEventType.refund
        : RegExp(r'\b(retrait|withdrawal|dab)\b').hasMatch(all)
        ? PaymentEventType.withdrawal
        : PaymentEventType.payment;
    for (final line in {
      ...parts,
      for (final body in [raw.bigText, raw.text])
        '${raw.title} $body'.replaceAll(_spaces, ' ').trim(),
    }) {
      for (final template in walletTemplates) {
        final match = template.regex.firstMatch(line);
        if (match == null) continue;
        final digits = match.namedGroup('amount')!.replaceAll(' ', '');
        final decimal = RegExp(r'[.,]\d{1,2}$').firstMatch(digits);
        final whole = digits
            .substring(0, decimal?.start)
            .replaceAll(RegExp('[.,]'), '');
        final value = double.tryParse(
          decimal == null
              ? whole
              : '$whole.${digits.substring(decimal.start + 1)}',
        );
        if (value == null || !value.isFinite || value <= 0 || value > 100000) {
          return const ParseResult.ignored('amount');
        }
        final currency = switch (match.namedGroup('currency')!.toUpperCase()) {
          'DH' || 'DHS' => 'MAD',
          '€' => 'EUR',
          r'$' => 'USD',
          final code => code,
        };
        final merchant = _merchant(match.namedGroup('merchant') ?? '');
        return ParseResult.found(
          PaymentEvent(
            eventKey: '${raw.package}:${raw.key}:${raw.postTimeMs}',
            type: template.type ?? type,
            amount: value,
            currency: currency,
            merchant: merchant,
            time: DateTime.fromMillisecondsSinceEpoch(raw.postTimeMs),
            sourcePackage: raw.package,
            templateId: template.id,
          ),
        );
      }
    }
    return const ParseResult.ignored('unknown');
  }

  String _merchant(String input) {
    final name = input
        .replaceFirst(
          RegExp(
            r'\s*(?:(?:card|carte)\s*)?[•*x]{2,}\s*\d{4}.*$',
            caseSensitive: false,
          ),
          '',
        )
        .replaceFirst(
          RegExp(
            r'(?:[\s,.-]+(?:casa(?:blanca)?|rabat|berkane|tanger|marrakech|terminal\s*#?\w+|tpe\s*\w+|ma|\d{4,}))+[. ]*$',
            caseSensitive: false,
          ),
          '',
        )
        .replaceFirst(RegExp(r'[.,\s]+$'), '')
        .trim();
    if (name.length > 100 || RegExp(r'\d{6}').hasMatch(name)) return '';
    return name
        .toLowerCase()
        .split(' ')
        .where((w) => w.isNotEmpty)
        .map((w) => w[0].toUpperCase() + w.substring(1))
        .join(' ');
  }
}
