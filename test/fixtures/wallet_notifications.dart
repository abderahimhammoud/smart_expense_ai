import 'package:smart_expense_ai/wallet_capture/models.dart';

const walletPackage = 'com.google.android.apps.walletnfcrel';
final now = DateTime(2026, 1, 15, 12);
RawNotification notice(
  String text, {
  String key = 'fixture',
  String title = '',
  String big = '',
  DateTime? at,
  String package = walletPackage,
}) => RawNotification(
  key: key,
  package: package,
  postTimeMs: (at ?? now).millisecondsSinceEpoch,
  title: title,
  text: text,
  bigText: big,
);
const paid = 'Paid 25.00 MAD to Marjane';
const foreign = 'You paid €12.50 at Coffee House';
const refund = 'Remboursement de 30,00 MAD par Zara Home';
const withdrawal = 'Retrait DAB 200,00 MAD';
const taxi = 'Paid 26 MAD to Taxi Express';
final valid = <(RawNotification, double, String, String, PaymentEventType)>[
  (notice(paid), 25, 'MAD', 'Marjane', PaymentEventType.payment),
  (
    notice('Payé 25,00 MAD chez Marjane'),
    25,
    'MAD',
    'Marjane',
    PaymentEventType.payment,
  ),
  (
    notice('Paiement de 1 250,00 MAD à ELECTRO PLUS CASA'),
    1250,
    'MAD',
    'Electro Plus',
    PaymentEventType.payment,
  ),
  (notice(foreign), 12.50, 'EUR', 'Coffee House', PaymentEventType.payment),
  (
    notice('Carte •••• 1234 : 45,00 DH - PHARMACIE CENTRALE'),
    45,
    'MAD',
    'Pharmacie Centrale',
    PaymentEventType.payment,
  ),
  (
    notice('25 MAD • Taxi Express', title: 'Payment'),
    25,
    'MAD',
    'Taxi Express',
    PaymentEventType.payment,
  ),
  (
    notice(r'Payment of $9.99 to Spotify'),
    9.99,
    'USD',
    'Spotify',
    PaymentEventType.payment,
  ),
  (notice(refund), 30, 'MAD', 'Zara Home', PaymentEventType.refund),
  (notice(withdrawal), 200, 'MAD', '', PaymentEventType.withdrawal),
  (
    notice('Refund 1,250.00 USD from TEST'),
    1250,
    'USD',
    'Test',
    PaymentEventType.refund,
  ),
  (
    notice('Payment reversed 1.250,00 DHS'),
    1250,
    'MAD',
    '',
    PaymentEventType.refund,
  ),
  (notice('Withdrawal 80 DH'), 80, 'MAD', '', PaymentEventType.withdrawal),
  (notice('', title: paid), 25, 'MAD', 'Marjane', PaymentEventType.payment),
  (notice('', big: taxi), 26, 'MAD', 'Taxi Express', PaymentEventType.payment),
  (
    notice('PAID 1\u202f250,50 mad TO CAFe'),
    1250.5,
    'MAD',
    'Cafe',
    PaymentEventType.payment,
  ),
  (
    notice('payé 1\u00a0250,00 dhs chez test'),
    1250,
    'MAD',
    'Test',
    PaymentEventType.payment,
  ),
  (
    notice('Paid 22 MAD to TEST  ONE **** 0000'),
    22,
    'MAD',
    'Test One',
    PaymentEventType.payment,
  ),
  (
    notice('Paid 22 MAD to TEST CASA TPE 1234'),
    22,
    'MAD',
    'Test',
    PaymentEventType.payment,
  ),
  (notice('25 MAD', title: 'Payment'), 25, 'MAD', '', PaymentEventType.payment),
  (
    notice('Paid EUR 5.50 at Shop'),
    5.5,
    'EUR',
    'Shop',
    PaymentEventType.payment,
  ),
];
final ignored = [
  ('Your verification code is 482913', 'otp'),
  ('Solde disponible : 1 250,00 MAD', 'balance'),
  ('-50% sur vos achats chez Marjane', 'promo'),
  ('', 'unknown'),
  ('Paid to Shop', 'unknown'),
  ('OTP 123456 Paid 10 MAD', 'otp'),
  ('x' * 50000, 'unknown'),
  ('Balance paid 3 MAD', 'balance'),
  ('Paid 0 MAD', 'amount'),
  ('Payment declined 10 MAD', 'failed'),
  ('Paid 10 GBP', 'unknown'),
  ('Paid 60 MAD to Test 25%', 'promo'),
];
