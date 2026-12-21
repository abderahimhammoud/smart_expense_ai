import 'dart:convert';


import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:smart_expense_ai/database/database_helper.dart';
import 'package:smart_expense_ai/language.dart';
import 'package:smart_expense_ai/providers/auth_provider.dart';
import 'package:smart_expense_ai/providers/budget_provider.dart';
import 'package:smart_expense_ai/providers/expense_provider.dart';
import 'package:smart_expense_ai/providers/rules_provider.dart';
import 'package:smart_expense_ai/repositories/cloud_expense_repository.dart';
import 'package:smart_expense_ai/repositories/user_repository.dart';
import 'package:smart_expense_ai/screens/cloud_card.dart';
import 'package:smart_expense_ai/screens/login_screen.dart';
import 'package:smart_expense_ai/screens/settings_screen.dart';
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
  bool needsConsent = false;
  @override
  DateTime? get lastSync => null;
  @override
  Future<void> pauseSync() async {
    needsConsent = true;
    notifyListeners();
  }

  @override
  Future<void> allowSync() async {
    needsConsent = false;
    notifyListeners();
  }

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

class _LocalProfile extends AuthProvider {
  @override
  String get userId => 'local-member';
  @override
  String get name => 'Nora Amrani';
  @override
  bool get isAuthenticated => true;
  @override
  String get email => 'nora@example.org';
}

class _LocalSession extends _Session {
  @override
  bool get cached => false;
  @override
  bool get signedIn => false;
}

void main() {
  testWidgets('first launch can change language before signing in', (t) async {
    SharedPreferences.setMockInitialValues({});
    final language = AppLanguage();
    await t.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: language),
          ChangeNotifierProvider(create: (_) => AuthProvider()),
        ],
        child: Consumer<AppLanguage>(
          builder: (context, l, _) => MaterialApp(
            locale: l.locale,
            supportedLocales: AppLanguage.locales,
            localizationsDelegates: AppLanguage.delegates,
            home: const LoginScreen(),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    await t.tap(find.text('Français'));
    await t.pumpAndSettle();
    await t.tap(find.text('English'));
    await t.pumpAndSettle();
    expect(find.text('Continue without an account'), findsOneWidget);
    expect(find.byType(TextFormField), findsNothing);
    await t.tap(find.byType(OutlinedButton));
    await t.pumpAndSettle();
    expect(find.byType(TextFormField), findsNWidgets(2));
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(find.byType(TextFormField), findsNothing);
    expect(find.text('Continue without an account'), findsOneWidget);
  });

  testWidgets('Settings offers a cancellable local demo with Arabic digits', (
    t,
  ) async {
    final session = _LocalSession();
    await t.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AuthProvider>(create: (_) => _LocalProfile()),
          ChangeNotifierProvider<CloudSession>.value(value: session),
          ChangeNotifierProvider(create: (_) => AppLanguage()),
          ChangeNotifierProvider(create: (_) => BudgetProvider()),
        ],
        child: const MaterialApp(home: SettingsScreen()),
      ),
    );
    await t.enterText(find.byType(TextField), 'premium');
    await t.pumpAndSettle();
    expect(find.text('Se déconnecter'), findsNothing);
    await t.tap(find.text('Tester Premium'));
    await t.pumpAndSettle();
    expect(
      find.textContaining('Les services en ligne restent verrouillés'),
      findsOneWidget,
    );
    await t.tap(find.text('Annuler'));
    await t.pumpAndSettle();
    expect(session.premium, isFalse);
    await t.tap(find.text('Tester Premium'));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextFormField), '٤٢٤٢٤٢');
    await t.tap(find.text('Simuler le paiement'));
    await t.pumpAndSettle();
    expect(find.text('Premium · Démo'), findsOneWidget);
    expect(find.text('Tester Premium'), findsNothing);
    await t.enterText(find.byType(TextField), 'sauvegarde');
    await t.pumpAndSettle();
    await t.tap(find.text('Sauvegarde et confidentialité'));
    await t.pumpAndSettle();
    expect(find.text('Synchronisation désactivée'), findsOneWidget);
    expect(find.textContaining('Les plafonds par catégorie'), findsOneWidget);
    expect(find.text('Activer la synchronisation'), findsNothing);
  });

  testWidgets('local login shows a single profile with an upgrade path', (
    t,
  ) async {
    await t.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AuthProvider>(create: (_) => _LocalProfile()),
          ChangeNotifierProvider<CloudSession>(create: (_) => _LocalSession()),
          ChangeNotifierProvider(create: (_) => BudgetProvider()),
        ],
        child: const MaterialApp(home: SettingsScreen()),
      ),
    );
    expect(find.textContaining('Nora Amrani'), findsOneWidget);
    await t.tap(find.text('Mon profil'));
    await t.pumpAndSettle();
    expect(find.text('Se connecter à un compte'), findsNothing);
    expect(find.text('Connecté'), findsOneWidget);
    await t.tap(find.text('Modifier le profil'));
    await t.pumpAndSettle();
    expect(find.byType(TextFormField), findsNWidgets(3));
    await t.pageBack();
    await t.pumpAndSettle();
    expect(find.textContaining('Seul le badge Premium change'), findsOneWidget);
    await t.tap(find.text('Passer à Premium'));
    await t.pumpAndSettle();
    expect(find.byType(LoginScreen), findsNothing);
    expect(find.textContaining('424242'), findsOneWidget);
    await t.enterText(find.byType(TextFormField), '111111');
    await t.tap(find.text('Simuler le paiement'));
    await t.pumpAndSettle();
    expect(find.textContaining('Code incorrect'), findsOneWidget);
    await t.enterText(find.byType(TextFormField), '424242');
    await t.tap(find.text('Simuler le paiement'));
    await t.pumpAndSettle();
    expect(find.text('Premium · Démo'), findsOneWidget);
    expect(find.text('Passer à Premium'), findsNothing);
  });

  test('personal details persist separately for each user', () async {
    SharedPreferences.setMockInitialValues({});
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    final db = DatabaseHelper.forTesting(databasePath: ':memory:');
    addTearDown(db.close);
    final users = UserRepository(databaseHelper: db);
    final auth = AuthProvider(userRepository: users);
    await auth.local();
    await auth.saveProfile(
      'local',
      'Nora',
      'El Amrani',
      28,
      Uint8List.fromList([1, 2, 3]),
    );
    await CloudExpenseRepository(db)
        .prepare('cloud:demo', 'demo@example.org', null);
    await auth.activate('cloud:demo');
    expect(auth.avatar, isNull);
    expect(auth.age, isNull);
    await auth.saveProfile('cloud:demo', 'Adam', 'Ali', 30, null);
    await auth.activate('local');
    expect(auth.firstName, 'Nora');
    expect(auth.lastName, 'El Amrani');
    expect(auth.age, 28);
    expect(auth.avatar, [1, 2, 3]);
    await auth.activate('cloud:demo');
    expect(auth.name, 'Adam Ali');
    expect(auth.email, 'demo@example.org');
  });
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
    await t.tap(find.text('Se connecter à un compte'));
    await t.pumpAndSettle();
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
      expect(
        find.widgetWithText(
          AlertDialog,
          'Simulation uniquement. Aucun débit réel.',
        ),
        findsOneWidget,
      );
      if (confirm) await t.enterText(find.byType(TextFormField), '424242');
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
    await t.scrollUntilVisible(find.text('Suspendre la synchronisation'), 100);
    await t.pumpAndSettle();
    await t.tap(find.text('Suspendre la synchronisation'));
    await t.pumpAndSettle();
    expect(find.text('Synchronisation désactivée'), findsOneWidget);
    expect(find.text('Synchroniser et restaurer'), findsNothing);
    await t.tap(find.text('Activer la synchronisation'));
    await t.pumpAndSettle();
    expect(find.text('Synchronisation activée'), findsOneWidget);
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
    FlutterSecureStorage.setMockInitialValues({});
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
    await auth.local();
    await session.simulatePayment();
    expect(session.premium, isTrue);
    expect(session.token, isNull);
    expect(paths, isEmpty);
    final restored = CloudSession(
      auth,
      CloudExpenseRepository(db),
      ExpenseProvider(),
      BudgetProvider(),
      RulesProvider(),
      null,
    );
    addTearDown(restored.dispose);
    await restored.loadDemoPayments();
    expect(restored.premium, isTrue);
    await session.connect('demo@example.org', 'test', (_) async => false);
    expect(session.premium, isFalse);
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
    final last = session.lastSync;
    expect(last, isNotNull);
    await session.pauseSync();
    expect(session.needsConsent, isTrue);
    final reopened = CloudSession(
      auth,
      CloudExpenseRepository(db),
      ExpenseProvider(),
      BudgetProvider(),
      RulesProvider(),
      null,
      clientFactory: session.clientFactory,
    );
    addTearDown(reopened.dispose);
    paths.clear();
    await reopened.restore();
    expect(paths, ['/profile']);
    expect(reopened.token, 'example');
    expect(reopened.needsConsent, isTrue);
    paths.clear();
    await session.sync();
    expect(paths, ['/profile']);
    expect(session.lastSync, last);
    await session.disconnect(false);
    expect(session.lastSync, isNull);
    expect(await const FlutterSecureStorage().readAll(), isEmpty);
    await session.connect('demo@example.org', 'test', (_) async => false);
    expect(session.needsConsent, isTrue);
    expect(session.lastSync, last);
    expect(paths, isNot(contains('/sync')));
    await session.allowSync();
    expect(paths.last, '/sync');
    premium = false;
    await session.sync();
    expect(session.signedIn, true);
    expect(session.token, isNull);
    expect(paths.last, '/profile');
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('monthly_bills_v1:cloud:demo', 'private');
    await prefs.setString('monthly_bills_v1:local', 'keep');
    final photoKey =
        'photo_expense_v1.${base64Url.encode(utf8.encode("cloud:demo"))}';
    await prefs.setString(photoKey, 'private');
    await session.disconnect(false);
    expect(prefs.getString(photoKey), 'private');
    expect(auth.userId, isNull);
    premium = true;
    await prefs.remove('localOnly:cloud:demo');
    paths.clear();
    await session.connect('demo@example.org', 'test', (_) async => false);
    await session.sync();
    expect(session.needsConsent, isTrue);
    expect(paths, isNot(contains('/sync')));
    await session.disconnect(true);
    expect(auth.userId, isNull);
    expect(prefs.containsKey(photoKey), isFalse);
    expect(prefs.containsKey('lastSync:cloud:demo'), isFalse);
    expect(prefs.getString('monthly_bills_v1:cloud:demo'), isNull);
    expect(prefs.getString('monthly_bills_v1:local'), 'keep');
    expect(
      await UserRepository(databaseHelper: db).findById('cloud:demo'),
      isNull,
    );
  });
}
