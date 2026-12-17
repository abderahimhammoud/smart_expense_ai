import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smart_expense_ai/providers/expense_provider.dart';
import 'package:smart_expense_ai/providers/rules_provider.dart';
import 'package:smart_expense_ai/routes.dart';
import 'package:smart_expense_ai/services/storage_service.dart';
import 'package:smart_expense_ai/wallet_capture/capture_provider.dart';
import 'package:smart_expense_ai/wallet_capture/capture_inbox_screen.dart';
import 'package:smart_expense_ai/wallet_capture/learn_mode_screen.dart';
import 'package:smart_expense_ai/wallet_capture/wallet_capture_screen.dart';

import 'fixtures/fake_capture_service.dart';
import 'fixtures/wallet_notifications.dart';

void main() {
  late FakeNotificationCaptureService service;
  late CaptureProvider p;
  Future<void> prepare() async {
    SharedPreferences.setMockInitialValues({});
    service = FakeNotificationCaptureService();
    p = CaptureProvider(
      featureEnabled: true,
      service: service,
      expenses: ExpenseProvider(),
      rules: RulesProvider(),
      storage: StorageService(),
      clock: () => now,
    );
    await p.initialize();
  }

  Future<void> show(WidgetTester t, Widget screen) async {
    await t.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: p),
          ChangeNotifierProvider.value(value: p.expenses),
          ChangeNotifierProvider.value(value: p.rules),
        ],
        child: MaterialApp(home: screen, onGenerateRoute: onGenerateRoute),
      ),
    );
    await t.pumpAndSettle();
  }

  testWidgets('access gates capture and requires explanation', (t) async {
    await prepare();
    service.granted = false;
    await p.sync();
    await show(t, const WalletCaptureScreen());
    expect(
      t.widget<SwitchListTile>(find.byType(SwitchListTile).first).onChanged,
      isNull,
    );
    await t.tap(find.text("Autoriser l'accès aux notifications"));
    await t.pumpAndSettle();
    expect(find.text('Continuer'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });
  testWidgets('learning expires and clears temporary content', (t) async {
    await prepare();
    await p.configure(enable: true);
    await show(t, const LearnModeScreen());
    await t.tap(find.text('Démarrer pendant 5 min'));
    await t.pump();
    service.buffer.add(notice(paid));
    await t.pump(const Duration(seconds: 3));
    await t.pump();
    expect(find.text(walletPackage), findsOneWidget);
    await t.pump(const Duration(minutes: 5));
    await t.pump();
    expect(service.buffer, isEmpty);
    expect(find.text(walletPackage), findsNothing);
  });
  testWidgets('cancel edit creates nothing, accept once', (t) async {
    await prepare();
    await p.configure(enable: true, auto: false);
    service.queue.add(notice(taxi));
    await p.sync();
    await show(t, const CaptureInboxScreen());
    await t.tap(find.text('Modifier'));
    await t.pumpAndSettle();
    expect(find.text('Taxi Express'), findsOneWidget);
    await t.pageBack();
    await t.pumpAndSettle();
    expect(p.expenses.all, isEmpty);
    await t.tap(find.text('Accepter'));
    await t.pumpAndSettle();
    expect(p.expenses.all.single.description, 'Taxi Express');
  });
}
