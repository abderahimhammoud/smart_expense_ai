import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:smart_expense_ai/database/database_helper.dart';
import 'package:smart_expense_ai/providers/auth_provider.dart';
import 'package:smart_expense_ai/providers/budget_provider.dart';
import 'package:smart_expense_ai/providers/expense_provider.dart';
import 'package:smart_expense_ai/providers/rules_provider.dart';
import 'package:smart_expense_ai/repositories/cloud_expense_repository.dart';
import 'package:smart_expense_ai/repositories/user_repository.dart';
import 'package:smart_expense_ai/screens/cloud_card.dart';
import 'package:smart_expense_ai/screens/login_screen.dart';
import 'package:smart_expense_ai/services/cloud_session.dart';

class _Profile extends AuthProvider {
  @override
  String get userId => 'cloud:demo';
  @override
  String get name => 'demo@example.org';
}

class _Session extends ChangeNotifier implements CloudSession {
  @override
  bool get cached => true;
  @override
  bool get signedIn => true;
  @override
  bool premium = false;
  @override
  bool get busy => false;
  @override
  Future<void> simulatePayment() => sync();
  @override
  Future<bool> connect(
    String email,
    String password,
    Future<bool?> Function(bool) consent, {
    bool register = false,
  }) async {
    throw const LoginRejected();
  }

  @override
  bool get needsConsent => false;
  @override
  String get status => 'OK';
  @override
  Future<void> sync() async {
    premium = true;
    notifyListeners();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  testWidgets('single sign-in form handles server rejection', (t) async {
    await t.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AuthProvider>(create: (_) => _Profile()),
          ChangeNotifierProvider<CloudSession>(create: (_) => _Session()),
        ],
        child: const MaterialApp(home: LoginScreen()),
      ),
    );
    expect(find.byType(TextFormField), findsNWidgets(2));
    await t.enterText(find.byType(TextFormField).first, 'example@example.org');
    await t.enterText(find.byType(TextFormField).last, 'incorrect');
    await t.ensureVisible(find.text('Se connecter'));
    await t.tap(find.text('Se connecter'));
    await t.pumpAndSettle();
    expect(find.textContaining('mot de passe incorrect'), findsOneWidget);
  });
  testWidgets('payment is cancellable and requires confirmation', (t) async {
    final session = _Session();
    await t.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AuthProvider>(create: (_) => _Profile()),
          ChangeNotifierProvider<CloudSession>.value(value: session),
        ],
        child: const MaterialApp(home: ProfileScreen()),
      ),
    );
    await t.scrollUntilVisible(find.text('Passer à Premium'), 180);
    await t.pumpAndSettle();
    for (final confirm in [false, true]) {
      await t.tap(find.text('Passer à Premium'));
      await t.pumpAndSettle();
      expect(find.textContaining('Aucun débit réel'), findsOneWidget);
      await t.tap(find.text(confirm ? 'Simuler le paiement' : 'Annuler'));
      await t.pumpAndSettle();
      expect(session.premium, confirm);
    }
  });
  testWidgets('profile displays free access then refreshes the plan', (
    t,
  ) async {
    await t.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AuthProvider>(create: (_) => _Profile()),
          ChangeNotifierProvider<CloudSession>(create: (_) => _Session()),
        ],
        child: const MaterialApp(home: Scaffold(body: CloudCard())),
      ),
    );
    await t.tap(find.text('Mon profil'));
    await t.pumpAndSettle();
    expect(find.text('demo@example.org'), findsOneWidget);
    expect(find.text('Gratuit'), findsOneWidget);
    expect(find.byIcon(Icons.lock_outline), findsNWidgets(3));
    expect(find.text('Synchroniser et restaurer'), findsNothing);
    await t.scrollUntilVisible(find.text('Actualiser le statut'), 200);
    await t.pumpAndSettle();
    await t.tap(find.text('Actualiser le statut'));
    await t.pumpAndSettle();
    expect(find.text('Synchroniser et restaurer'), findsOneWidget);
    await t.scrollUntilVisible(find.text('Premium'), -200);
    expect(find.text('Premium'), findsOneWidget);
    expect(find.byIcon(Icons.lock_outline), findsNothing);
  });

  test('free session retains login, never uploads before consent and handles downgrade', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    addTearDown(() {
      debugDefaultTargetPlatformOverride = null;
    });
    SharedPreferences.setMockInitialValues({});
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    final db = DatabaseHelper.forTesting(databasePath: ':memory:');
    addTearDown(db.close);
    final auth = AuthProvider(
      userRepository: UserRepository(databaseHelper: db),
    );
    var premium = false;
    final paths = <String>[];
    final session = CloudSession(
      auth,
      CloudExpenseRepository(db),
      ExpenseProvider(),
      BudgetProvider(),
      RulesProvider(),
      null,
      clientFactory: () => MockClient((request) async {
        paths.add(request.url.path);
        return http.Response(
          jsonEncode({
            'id': 'demo',
            'email': 'demo@example.org',
            'premium': premium,
            'token': 'example',
            'records': [],
          }),
          200,
        );
      }),
    );
    addTearDown(session.dispose);
    await session.connect('demo@example.org', 'test', (_) async => false);
    expect(session.signedIn, true);
    expect(session.token, isNull);
    await session.sync();
    expect(paths, ['/login', '/profile']);
    premium = true;
    await session.sync();
    expect(session.needsConsent, true);
    expect(paths, isNot(contains('/sync')));
    await session.allowSync();
    expect(paths.last, '/sync');
    expect(session.token, 'example');
    premium = false;
    await session.sync();
    expect(session.signedIn, true);
    expect(session.token, isNull);
    expect(paths.last, '/profile');
  });
}
