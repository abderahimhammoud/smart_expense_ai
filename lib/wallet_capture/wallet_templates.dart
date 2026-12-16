import 'models.dart';

class WalletTemplate {
  WalletTemplate(this.id, String pattern, [this.type])
    : regex = RegExp(pattern, caseSensitive: false, unicode: true);
  final String id;
  final RegExp regex;
  final PaymentEventType? type;
}

const _amount = r'(?<amount>(?:\d{1,3}(?:[ ,.]\d{3})+|\d+)(?:[.,]\d{1,2})?)';
const _currency = r'(?<currency>MAD|DHS?|EUR|USD|€|\$)';
const _action =
    r'(?:paid|payé|paiement|payment|achat|purchase|remboursement|refund(?:ed)?|reversed|retrait(?: dab)?|withdrawal|dab)(?: de| of)?\s*[:\-]?\s*';
const _tail =
    r'(?:(?:\s+(?:to|at|chez|à|par|from|by|auprès de)\s+|\s*[-–•:]\s*)(?<merchant>[^;\n|]{1,120}))?[.!]?\s*$';
final walletTemplates = [
  WalletTemplate('amount-first', '$_action$_amount\\s*$_currency$_tail'),
  WalletTemplate('currency-first', '$_action$_currency\\s*$_amount$_tail'),
  WalletTemplate(
    'card',
    r'(?:carte|card)\s*[•*x]+\s*\d{4}\s*:\s*'
        '$_amount\\s*$_currency$_tail',
  ),
  WalletTemplate(
    'separator',
    r'^'
        '$_amount\\s*$_currency'
        r'\s*[-–•]\s*(?<merchant>[^;\n|]{1,120})$',
  ),
];
