import 'package:smart_expense_ai/services/cloud_session.dart';

import 'dart:async';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:smart_expense_ai/widgets/financial_overview_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smart_expense_ai/main.dart' show AuthGate, AuthDataSync;
import 'package:smart_expense_ai/models/budget.dart';
import 'package:smart_expense_ai/models/category_rule.dart';
import 'package:smart_expense_ai/models/expense.dart';
import 'package:smart_expense_ai/providers/auth_provider.dart';
import 'package:smart_expense_ai/providers/budget_provider.dart';
import 'package:smart_expense_ai/providers/expense_provider.dart';
import 'package:smart_expense_ai/providers/rules_provider.dart';
import 'package:smart_expense_ai/providers/theme_provider.dart';
import 'package:smart_expense_ai/repositories/user_repository.dart';
import 'package:smart_expense_ai/repositories/expense_repository.dart';
import 'package:smart_expense_ai/repositories/budget_repository.dart';
import 'package:smart_expense_ai/repositories/rules_repository.dart';
import 'package:smart_expense_ai/screens/home_shell.dart';
import 'package:smart_expense_ai/screens/settings_screen.dart';
import 'package:smart_expense_ai/screens/login_screen.dart';
import 'package:smart_expense_ai/services/classifier_service.dart';
import 'package:smart_expense_ai/services/storage_service.dart';
import 'package:smart_expense_ai/services/session_service.dart';
import 'package:smart_expense_ai/theme/app_theme.dart';
import 'package:smart_expense_ai/utils/formatters.dart';
import 'package:smart_expense_ai/utils/validators.dart';
import 'package:smart_expense_ai/wallet_capture/ai_labs_provider.dart';
import 'package:smart_expense_ai/wallet_capture/capture_provider.dart';
import 'package:smart_expense_ai/coach/provider.dart';
import 'package:smart_expense_ai/coach/online.dart';
import 'package:smart_expense_ai/coach/settings.dart';
import 'package:smart_expense_ai/photo_expense/photo_provider.dart';
import 'package:smart_expense_ai/photo_expense/ocr.dart';

import 'fixtures/photo_expense_fixtures.dart' as fixture;
import 'photo_provider_test.dart' show Memory, FakeFiles;
import 'fixtures/fake_capture_service.dart';

class _Session extends SessionService {
  int calls = 0;
  bool fail = false;
  @override
  Future<String?> getCurrentUserId() async => 'private-id';
  @override
  Future<void> clearSession() async {
    calls++;
    if (fail) throw StateError('private-error');
  }
}

class _Users extends UserRepository {
  bool incomplete = false;
  @override
  Future<Map<String, Object?>?> findById(String userId) async => {
    'id': userId,
    if (!incomplete) ...{'name': 'Nora Amrani', 'email': 'nora@example.test'},
    'password_hash': 'private-hash',
  };
}

class _Expenses extends ExpenseRepository {
  @override
  Future<List<Expense>> getAll(String userId) async => [
    Expense(
      id: 'e',
      description: 'Trajet',
      date: DateTime.now(),
      amountMad: 42,
      category: 'Transport',
    ),
  ];
}

class _RetryExpenses extends _Expenses {
  int calls = 0;
  @override
  Future<List<Expense>> getAll(String userId) async {
    if (++calls == 1) throw StateError('private storage error');
    return super.getAll(userId);
  }
}

class _Budgets extends BudgetRepository {
  @override
  Future<List<Budget>> getAll(String userId) async => [
    Budget(month: monthKey(DateTime.now()), limitMad: 543),
  ];
}

class _Rules extends RulesRepository {
  @override
  Future<List<CategoryRule>> getAll(String userId) async => [
    const CategoryRule(keyword: 'tramway', category: 'Transport', isUser: true),
  ];
}

class _Labs extends AiLabsProvider {
  @override
  bool get coach => true;
  @override
  bool get walletCapture => true;
  @override
  bool get photoExpense => true;
}

class _Service extends FakeNotificationCaptureService {
  int requests = 0;
  @override
  Future<void> openAccessSettings() async {
    requests++;
  }
}

class _PremiumSession extends ChangeNotifier implements CloudSession {
  @override
  String get token => 'fixture-session';
  @override
  bool get premium => true;
  @override
  bool get signedIn => true;
  @override
  bool get cached => false;
  @override
  bool get busy => false;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _SwitchingAuth extends AuthProvider {
  String? id = 'A';
  @override
  String? get userId => id;
  @override
  bool get isAuthenticated => id != null;
  @override
  bool get isInitialized => true;
  @override
  Future<void> logout() async {
    id = null;
    notifyListeners();
  }

  void second() {
    id = 'B';
    notifyListeners();
  }
}

class _AccountBudgets extends BudgetRepository {
  @override
  Future<List<Budget>> getAll(String id) async => [
    Budget(month: monthKey(DateTime.now()), limitMad: id == 'A' ? 4321 : 500),
  ];
}

void main() {
  testWidgets('Profile load failure hides the ledger until retry succeeds', (
    t,
  ) async {
    final repo = _RetryExpenses();
    await t.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AuthProvider>(create: (_) => _SwitchingAuth()),
          ChangeNotifierProvider(
            create: (_) => ExpenseProvider(repository: repo),
          ),
          ChangeNotifierProvider(
            create: (_) => BudgetProvider(repository: _Budgets()),
          ),
          ChangeNotifierProvider(
            create: (_) => RulesProvider(repository: _Rules()),
          ),
        ],
        child: const AuthDataSync(child: MaterialApp(home: AuthGate())),
      ),
    );
    await t.pumpAndSettle();
    expect(find.byType(HomeShell), findsNothing);
    expect(find.textContaining('private storage error'), findsNothing);
    await t.tap(find.text('Réessayer'));
    await t.pumpAndSettle();
    expect(repo.calls, 2);
    expect(find.byType(HomeShell), findsOneWidget);
    expect(
      t
          .element(find.byType(HomeShell))
          .read<ExpenseProvider>()
          .all
          .single
          .description,
      'Trajet',
    );
  });
  final month = monthKey(DateTime.now());
  late BudgetProvider budgets;
  late ExpenseProvider expenses;
  late RulesProvider rules;
  late ThemeProvider theme;
  late AuthProvider auth;
  late _Session session;
  late _Users users;
  late _Service service;
  late CoachProvider coach;
  late CaptureProvider capture;
  late PhotoExpenseProvider scanner;
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    budgets = BudgetProvider();
    expenses = ExpenseProvider();
    rules = RulesProvider();
    session = _Session();
    users = _Users();
    auth = AuthProvider(sessionService: session, userRepository: users);
  });
  Future<void> open(
    WidgetTester t, {
    bool account = false,
    bool tools = false,
    bool shell = false,
    bool reduced = false,
    bool dark = false,
  }) async {
    theme = ThemeProvider(
      storage: StorageService(),
      initial: dark ? ThemeMode.dark : ThemeMode.system,
    );
    if (account) {
      expenses = ExpenseProvider(repository: _Expenses());
      budgets = BudgetProvider(repository: _Budgets());
      rules = RulesProvider(repository: _Rules());
      await auth.initialize();
    }
    if (tools) {
      service = _Service()..granted = false;
      capture = CaptureProvider(
        featureEnabled: true,
        service: service,
        expenses: expenses,
        rules: rules,
        storage: StorageService(),
      );
      await capture.initialize();
      final files = FakeFiles();
      scanner = PhotoExpenseProvider(
        enabled: true,
        expenses: expenses,
        rules: rules,
        storage: Memory(),
        picker: files,
        ocr: FakeTextRecognizerService(fixture.clean),
        files: files,
      );
      await scanner.initialize();
      coach = CoachProvider(
        expenses,
        budgets,
        CoachSettingsProvider(StorageService()),
        remote: OnlineCoach(Uri.parse('https://example.test/coach')),
      );
    }
    final app = Consumer<ThemeProvider>(
      builder: (context, p, _) => MaterialApp(
        theme: AppTheme.light,
        darkTheme: AppTheme.dark,
        themeMode: p.mode,
        themeAnimationDuration: reduced
            ? Duration.zero
            : kThemeAnimationDuration,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: reduced),
          child: child!,
        ),
        home: account
            ? const AuthGate()
            : shell
            ? const HomeShell()
            : const SettingsScreen(),
      ),
    );
    await t.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => auth),
          ChangeNotifierProvider(create: (_) => expenses),
          ChangeNotifierProvider(create: (_) => budgets),
          ChangeNotifierProvider(create: (_) => rules),
          ChangeNotifierProvider(create: (_) => theme),
          if (tools) ...[
            ChangeNotifierProvider<CloudSession>(
              create: (_) => _PremiumSession(),
            ),
            ChangeNotifierProvider<AiLabsProvider>(create: (_) => _Labs()),
            ChangeNotifierProvider(create: (_) => coach),
            ChangeNotifierProvider(create: (_) => coach.settings),
            ChangeNotifierProvider(create: (_) => capture),
            ChangeNotifierProvider(create: (_) => scanner),
          ],
        ],
        child: account ? AuthDataSync(child: app) : app,
      ),
    );
    await t.pumpAndSettle();
    if (account || shell) await tap(t, find.byTooltip('Paramètres'));
  }

  testWidgets('Compte B, première image du Dashboard', (t) async {
    final auth = _SwitchingAuth();
    final e = ExpenseProvider(repository: _Expenses()),
        b = BudgetProvider(repository: _AccountBudgets());
    final pending = Completer<http.Response>();
    final coach = CoachProvider(
      e,
      b,
      CoachSettingsProvider(StorageService()),
      remote: OnlineCoach(
        Uri.parse('https://example.test/coach'),
        client: MockClient((_) => pending.future),
      ),
    );
    await t.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AuthProvider>.value(value: auth),
          ChangeNotifierProvider.value(value: e),
          ChangeNotifierProvider.value(value: b),
          ChangeNotifierProvider(
            create: (_) => RulesProvider(repository: _Rules()),
          ),
          ChangeNotifierProvider.value(value: coach),
        ],
        child: const AuthDataSync(child: MaterialApp(home: AuthGate())),
      ),
    );
    await t.pump(const Duration(milliseconds: 400));
    await t.pumpAndSettle();
    expect(coach.info.limit, 4321);
    final old = dailyText(coach.info);
    expect(
      find.descendant(
        of: find.byType(FinancialOverviewCard),
        matching: find.text(old),
      ),
      findsOneWidget,
    );
    await coach.ask('local');
    coach.setOnline('12345678');
    final request = coach.ask('pending');
    await t.pump();
    expect(coach.sending, true);
    await auth.logout();
    expect(coach.info.limit, isNull);
    expect(coach.context.all, isEmpty);
    expect(coach.tips, isEmpty);
    await t.pump();
    expect(find.byType(LoginScreen), findsOneWidget);
    expect(coach.online, false);
    expect(coach.messages, isEmpty);
    auth.second();
    await t.pump();
    expect(find.byType(FinancialOverviewCard), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(FinancialOverviewCard),
        matching: find.text(old),
      ),
      findsNothing,
    );
    await t.pump(const Duration(milliseconds: 40));
    await t.pump();
    pending.complete(http.Response('{"answer":"ancienne réponse"}', 200));
    await request;
    await t.pump();
    expect(coach.messages, isEmpty);
    expect(b.infoFor(monthKey(DateTime.now()), 0).limit, 500);
    final stale = find
        .descendant(
          of: find.byType(FinancialOverviewCard),
          matching: find.text(old),
        )
        .evaluate()
        .length;
    expect(coach.online, isFalse);
    expect(coach.sending, isFalse);
    await t.pump(const Duration(milliseconds: 350));
    expect(coach.info.limit, 500);
    expect(find.text(dailyText(coach.info)), findsOneWidget);
    await t.pumpWidget(const SizedBox());
    coach.dispose();
    expect(
      stale,
      0,
      reason: 'Aucun montant de A ne doit apparaître sur le Dashboard de B',
    );
  });
  testWidgets('Profil incomplet et modules désactivés', (t) async {
    users.incomplete = true;
    await open(t, account: true);
    expect(find.text('Mon compte'), findsOneWidget);
    expect(find.textContaining('private-'), findsNothing);
    expect(find.text('Assistant intelligent'), findsNothing);
    expect(find.text('Scanner et Wallet'), findsNothing);
  });
  for (final fail in [false, true]) {
    testWidgets(
      'Annulation puis déconnexion unique et isolation, erreur=$fail',
      (t) async {
        session.fail = fail;
        await open(t, account: true, tools: true);
        expect(find.text('Nora Amrani'), findsOneWidget);
        expect(find.text('NA'), findsOneWidget);
        expect(find.text('nora@example.test'), findsOneWidget);
        expect(find.text('tramway'), findsOneWidget);
        expect(find.text('543,00 MAD'), findsOneWidget);
        await coach.ask('conversation privée');
        coach.setOnline('12345678');
        await t.pumpAndSettle();
        await tap(t, find.text('Se déconnecter'));
        await tap(t, find.text('Annuler'));
        expect(session.calls, 0);
        expect(auth.isAuthenticated, isTrue);
        await tap(t, find.text('Se déconnecter'));
        final confirm = find.widgetWithText(FilledButton, 'Se déconnecter');
        await t.tap(confirm);
        await t.tap(confirm, warnIfMissed: false);
        await t.pumpAndSettle();
        expect(session.calls, 1);
        expect(find.byType(LoginScreen), findsOneWidget);
        expect(find.byType(HomeShell, skipOffstage: false), findsNothing);
        expect(expenses.all, isEmpty);
        expect(budgets.all, isEmpty);
        expect(rules.rules.where((r) => r.isUser), isEmpty);
        expect(coach.online, isFalse);
        expect(coach.messages, isEmpty);
        expect(find.textContaining('private-'), findsNothing);
        expect(
          find.textContaining('La session locale'),
          fail ? findsOneWidget : findsNothing,
        );
        await t.pumpWidget(const SizedBox());
      },
    );
  }
  testWidgets(
    'Budget absent, validation MAD, annulation et suppression confirmée',
    (t) async {
      budgets.setLimit('2000-01', 400);
      await open(t);
      expect(find.text('Aucun budget défini'), findsOneWidget);
      await tap(t, find.text('Définir le budget'));
      for (final value in ['', '-1', '0', 'abc', '100001']) {
        await t.enterText(find.byType(TextFormField), value);
        await tap(t, find.text('Enregistrer'));
        expect(
          find.text(
            Validators.validateAmount(value)!.replaceAll(' DH', ' MAD'),
          ),
          findsOneWidget,
        );
        expect(budgets.infoFor(month, 0).hasBudget, isFalse);
      }
      await t.enterText(find.byType(TextFormField), '2300,75');
      await tap(t, find.text('Enregistrer'));
      expect(budgets.infoFor(month, 0).limit, 2300.75);
      await tap(t, find.text('Modifier le budget'));
      await t.enterText(find.byType(TextFormField), '123.45');
      await tap(t, find.text('Annuler'));
      expect(budgets.infoFor(month, 0).limit, 2300.75);
      await tap(t, find.text('Modifier le budget'));
      await tap(t, find.text('Supprimer le budget'));
      await tap(t, find.widgetWithText(TextButton, 'Annuler').last);
      expect(budgets.infoFor(month, 0).limit, 2300.75);
      await tap(t, find.text('Supprimer le budget'));
      await tap(t, find.text('Supprimer'));
      expect(budgets.infoFor(month, 0).hasBudget, isFalse);
      expect(budgets.limitFor('2000-01'), 400);
    },
  );
  testWidgets('Budget actualisé entre les onglets et aucune limite fictive', (
    t,
  ) async {
    await open(t, shell: true);
    await t.pageBack();
    await t.pumpAndSettle();
    await tap(t, find.byTooltip('Statistiques'));
    expect(find.textContaining('1800,00 MAD'), findsNothing);
    await tap(t, find.byTooltip('Budget'));
    await tap(t, find.text('Définir le budget'));
    await t.enterText(find.byType(TextFormField), '2134.25');
    await tap(t, find.text('Enregistrer'));
    for (final tab in ['Statistiques', 'Accueil', 'Budget']) {
      await tap(t, find.byTooltip(tab));
      expect(find.textContaining('2134,25 MAD'), findsWidgets);
    }
  });
  testWidgets(
    'Règle UI-05 prioritaire, doublon, ajout, suppression et réinitialisation',
    (t) async {
      rules.addUserRule(
        const CategoryRule(keyword: 'bus', category: 'Loisirs'),
      );
      await open(t);
      expect(classify('Bus', rules.rules).category, 'Loisirs');
      await tap(t, find.text('Ajouter une règle'));
      await t.enterText(find.byType(TextField), 'tramdemo');
      await tap(t, find.text('Enregistrer'));
      expect(find.text('tramdemo'), findsOneWidget);
      await tap(t, find.text('Ajouter une règle'));
      await t.enterText(find.byType(TextField), 'TRAMDEMO');
      await tap(t, find.text('Enregistrer'));
      expect(find.textContaining('déjà existante'), findsOneWidget);
      await tap(t, find.text('Annuler'));
      await tap(t, find.byTooltip('Supprimer la règle tramdemo'));
      await tap(t, find.text('Annuler'));
      expect(find.text('tramdemo'), findsOneWidget);
      await tap(t, find.text('Réinitialiser les règles'));
      await tap(t, find.text('Annuler'));
      expect(classify('Bus', rules.rules).category, 'Loisirs');
      await tap(t, find.byTooltip('Supprimer la règle tramdemo'));
      await tap(t, find.text('Supprimer'));
      expect(find.text('tramdemo'), findsNothing);
      await tap(t, find.byTooltip('Supprimer la règle bus'));
      await tap(t, find.text('Supprimer'));
      expect(classify('Bus', rules.rules).category, 'Transport');
      expect(find.text('Aucune règle personnalisée.'), findsOneWidget);
    },
  );

  testWidgets('Permissions Wallet refusées et consentement du Coach', (
    t,
  ) async {
    await open(t, tools: true);
    expect(find.text('Photo en dépense'), findsOneWidget);
    expect(find.text('Accès aux notifications non accordé'), findsOneWidget);
    expect(service.requests, 0);
    expect(capture.active, isFalse);
    await tap(t, find.text('Ouvrir le Coach'));
    expect(coach.online, isFalse);
    await tap(t, find.text('Coach en ligne · OpenAI'));
    await tap(t, find.text('Annuler'));
    expect(coach.online, isFalse);
    await tap(t, find.text('Coach en ligne · OpenAI'));
    expect(find.text('Code du serveur'), findsNothing);
    await tap(t, find.text('Activer'));
    expect(coach.online, isTrue);
    await tap(t, find.text('Coach en ligne · OpenAI'));
    expect(coach.online, isFalse);
    await t.pageBack();
    await t.pumpAndSettle();
    await tap(t, find.text('Photo en dépense'));
    await tap(t, find.text('Conserver la photo'));
    expect(scanner.keepPhoto, isTrue);
    await tap(t, find.text('Effacer les données de scan'));
    await tap(t, find.text('Annuler'));
    expect(scanner.keepPhoto, isTrue);
    await t.pumpWidget(const SizedBox());
  });
  testWidgets('Thème réellement appliqué et relu après reconstruction', (
    t,
  ) async {
    await open(t);
    for (final mode in [ThemeMode.dark, ThemeMode.light, ThemeMode.system]) {
      await tap(
        t,
        find.text(switch (mode) {
          ThemeMode.dark => 'Sombre',
          ThemeMode.light => 'Clair',
          ThemeMode.system => 'Système',
        }),
      );
      expect(theme.mode, mode);
      expect(await ThemeProvider.loadMode(StorageService()), mode);
      if (mode != ThemeMode.system) {
        expect(
          Theme.of(t.element(find.byType(SettingsScreen))).brightness,
          mode == ThemeMode.dark ? Brightness.dark : Brightness.light,
        );
      }
    }
  });
  for (final dark in [false, true]) {
    testWidgets(
      'Petit écran, clavier, réduction des mouvements et texte à 200 % · $dark',
      (t) async {
        t.view.devicePixelRatio = 1;
        t.view.physicalSize = const Size(320, 640);
        t.platformDispatcher.textScaleFactorTestValue = 2;
        addTearDown(t.view.reset);
        addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);

        budgets.setLimit(month, 100000);
        await open(t, reduced: true, dark: dark);
        await tap(t, find.text('Modifier le budget'));
        t.view.viewInsets = const FakeViewPadding(bottom: 240);
        await t.enterText(find.byType(TextFormField), '123,45');
        await t.pumpAndSettle();
        await t.sendKeyEvent(LogicalKeyboardKey.tab);
        await t.pumpAndSettle();
        await tap(t, find.text('Enregistrer'));
        expect(budgets.limitFor(month), 123.45);
        expect(t.takeException(), isNull);
      },
    );
  }
}

Future<void> tap(WidgetTester t, Finder f) async {
  await t.ensureVisible(f);
  await t.pumpAndSettle();
  await t.tap(f);
  await t.pumpAndSettle();
}
