import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smart_expense_ai/providers/expense_provider.dart';
import 'package:smart_expense_ai/providers/rules_provider.dart';
import 'package:smart_expense_ai/services/storage_service.dart';
import 'package:smart_expense_ai/wallet_capture/capture_provider.dart';
import 'package:smart_expense_ai/wallet_capture/method_channel_capture.dart';

import 'fixtures/wallet_notifications.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('channel sends opt-in and imports a typed native queue row', () async {
    SharedPreferences.setMockInitialValues({});
    const channel = MethodChannel('finfloussi/wallet_capture');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    final configs = <bool>[];
    final row = notice(taxi);
    var queued = true;
    messenger.setMockMethodCallHandler(channel, (call) async {
      switch (call.method) {
        case 'isAccessGranted':
        case 'isConnected':
          return true;
        case 'setConfig':
          configs.add(call.arguments['enabled'] as bool);
          expect(call.arguments['allowlist'], contains(walletPackage));
          return null;
        case 'queueSize':
          return queued ? 1 : 0;
        case 'drainQueue':
          queued = false;
          return [
            {
              'key': row.key,
              'package': row.package,
              'postTimeMs': row.postTimeMs,
              'title': row.title,
              'text': row.text,
              'bigText': row.bigText,
            },
          ];
        default:
          throw StateError(call.method);
      }
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    final provider = CaptureProvider(
      featureEnabled: true,
      service: MethodChannelNotificationCaptureService(),
      expenses: ExpenseProvider(),
      rules: RulesProvider(),
      storage: StorageService(),
      clock: () => now,
    );
    await provider.initialize();
    expect(provider.expenses.all, isEmpty);
    await provider.configure(enable: true);
    await provider.sync();
    expect(provider.failed, isFalse);
    expect(configs, [false, true]);
    expect(provider.expenses.all.single.category, 'Transport');
    expect(provider.items.single.event.sourcePackage, walletPackage);
  });
}
