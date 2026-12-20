import 'package:flutter_test/flutter_test.dart';
import 'package:smart_expense_ai/wallet_capture/wallet_notification_parser.dart';

import 'fixtures/wallet_notifications.dart';

void main() {
  final parser = WalletNotificationParser();
  for (final (i, item) in valid.indexed) {
    test('fictional payment $i', () {
      final (raw, amount, currency, merchant, type) = item;
      final event = parser.parse(raw).event!;
      expect(
        (event.amount, event.currency, event.merchant, event.type),
        (amount, currency, merchant, type),
      );
    });
  }
  for (final (i, item) in ignored.indexed) {
    test(
      'ignore fixture $i',
      () => expect(parser.parse(notice(item.$1)).reason, item.$2),
    );
  }
}
