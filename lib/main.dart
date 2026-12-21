import 'services/plan_storage.dart';
import 'language.dart';
import 'repositories/cloud_expense_repository.dart';
import 'services/cloud_session.dart';
import 'database/database_helper.dart';

import 'dart:async';

import 'package:smart_expense_ai/photo_expense/android_scan.dart';
import 'package:smart_expense_ai/photo_expense/photo_provider.dart';
import 'package:smart_expense_ai/photo_expense/photo_screen.dart';

import 'package:smart_expense_ai/coach/provider.dart';

import 'coach/coach_screen.dart';

import 'package:smart_expense_ai/coach/online.dart';
import 'package:smart_expense_ai/coach/settings.dart';

import 'providers/theme_provider.dart';
import 'wallet_capture/ai_labs_provider.dart';
import 'wallet_capture/capture_provider.dart';
import 'wallet_capture/method_channel_capture.dart';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'theme/app_theme.dart';

import 'screens/home_shell.dart';
import 'screens/login_screen.dart';
import 'screens/finfloussi_splash_screen.dart';

import 'providers/expense_provider.dart';
import 'providers/recurring_provider.dart';
import 'providers/budget_provider.dart';
import 'repositories/budget_repository.dart';
import 'repositories/plan_repository.dart';
import 'providers/rules_provider.dart';
import 'providers/auth_provider.dart';

import 'services/storage_service.dart';
import 'routes.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final repository = CloudExpenseRepository(DatabaseHelper.instance);
  final storage = StorageService();
  final mode = await ThemeProvider.loadMode(storage);
  final language = AppLanguage();
  await language.load();

  final labs = AiLabsProvider();
  final plans = PlanStorage(DatabaseHelper.instance);
  final coachSettings = labs.coach ? CoachSettingsProvider(plans) : null;

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: labs),
        ChangeNotifierProvider.value(value: language),
        ChangeNotifierProvider(
          create: (_) => ThemeProvider(storage: storage, initial: mode),
        ),
        ChangeNotifierProvider(
          create: (_) => ExpenseProvider(repository: repository),
        ),
        ChangeNotifierProvider(
          lazy: false,
          create: (context) => RecurringProvider(
            context.read<ExpenseProvider>(),
            plans,
            language,
          ),
        ),
        ChangeNotifierProvider(
          create: (_) => BudgetProvider(
            categoryStore: CategoryLimitRepository(DatabaseHelper.instance),
            planStore: PlanRepository(DatabaseHelper.instance),
          ),
        ),
        ChangeNotifierProvider(create: (_) => RulesProvider()),
        ChangeNotifierProvider(create: (_) => AuthProvider()..initialize()),
        if (coachSettings != null) ...[
          ChangeNotifierProvider.value(value: coachSettings),
          ChangeNotifierProvider(
            lazy: false,
            create: (context) => CoachProvider(
              context.read<ExpenseProvider>(),
              context.read<BudgetProvider>(),
              coachSettings,
              recurring: context.read<RecurringProvider>(),
              remote: labs.coachOnline ? OnlineCoach.configured() : null,
            ),
          ),
        ],
        if (labs.walletCapture)
          ChangeNotifierProvider(
            lazy: false,
            create: (context) => CaptureProvider(
              featureEnabled: labs.walletCapture,
              service: MethodChannelNotificationCaptureService(),
              expenses: context.read<ExpenseProvider>(),
              rules: context.read<RulesProvider>(),
              storage: storage,
            ),
          ),
        if (labs.photoExpense)
          ChangeNotifierProvider(
            create: (context) => PhotoExpenseProvider(
              enabled: true,
              expenses: context.read<ExpenseProvider>(),
              rules: context.read<RulesProvider>(),
              storage: storage,
              wallet: context.read<CaptureProvider?>(),
              picker: AndroidPicker(),
              ocr: MlKitTextRecognizerService(),
              files: LocalPhotos(),
            ),
          ),
        ChangeNotifierProvider(
          lazy: false,
          create: (context) {
            final expenses = context.read<ExpenseProvider>();
            final bills = context.read<RecurringProvider>();
            final scanner = context.read<PhotoExpenseProvider?>();
            final wallet = context.read<CaptureProvider?>();
            return CloudSession(
              context.read<AuthProvider>(),
              repository,
              expenses,
              context.read<BudgetProvider>(),
              context.read<RulesProvider>(),
              context.read<CoachProvider?>(),
              clearProfileFiles: (owner) async {
                if (expenses.userId != owner ||
                    scanner?.busy == true ||
                    bills.busy) {
                  throw StateError('Profil indisponible');
                }
                await wallet?.eraseProfile(owner);
                await scanner?.clear();
                await bills.clearProfile(owner);
              },
            )..loadDemoPayments();
          },
        ),
      ],
      child: const AuthDataSync(child: MyApp()),
    ),
  );
}

// Synchroniser les données avec l'utilisateur connecté.
class AuthDataSync extends StatefulWidget {
  final Widget child;

  const AuthDataSync({super.key, required this.child});

  @override
  State<AuthDataSync> createState() => _AuthDataSyncState();
}

class _AuthDataSyncState extends State<AuthDataSync> {
  String? _readyUser;
  bool _failed = false;
  AuthProvider? _authProvider;

  ExpenseProvider? _expenseProvider;
  BudgetProvider? _budgetProvider;
  RulesProvider? _rulesProvider;

  String? _lastUserId;
  bool _hasSynced = false;
  int _generation = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();

    final auth = context.read<AuthProvider>();

    if (_authProvider != auth) {
      _authProvider?.removeListener(_onAuthChanged);

      _authProvider = auth;
      _expenseProvider = context.read<ExpenseProvider>();
      _budgetProvider = context.read<BudgetProvider>();
      _rulesProvider = context.read<RulesProvider>();

      auth.addListener(_onAuthChanged);

      // Les Providers parents ne peuvent pas notifier pendant ce build.
      // Relire la session si elle a changé avant la première image.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && identical(_authProvider, auth)) _syncUser(auth.userId);
      });
    }
  }

  void _onAuthChanged() {
    _syncUser(_authProvider?.userId);
  }

  void _syncUser(String? userId) {
    if (_hasSynced && userId == _lastUserId) {
      return;
    }

    _hasSynced = true;
    _lastUserId = userId;
    setState(() {
      _readyUser = null;
      _failed = false;
    });

    if (userId == null) {
      _generation++;
      unawaited(context.read<CoachSettingsProvider?>()?.switchProfile(null));
      unawaited(context.read<CaptureProvider?>()?.switchProfile(null));
      _expenseProvider?.clearUser();
      _budgetProvider?.clearUser();
      _rulesProvider?.clearUser();
      return;
    }

    unawaited(_loadUserData(userId));
  }

  Future<void> _loadUserData(String userId) async {
    final scanner = context.read<PhotoExpenseProvider?>();
    final generation = ++_generation;
    try {
      await Future.wait([
        if (context.read<CoachSettingsProvider?>() case final settings?)
          settings.switchProfile(userId),
        _expenseProvider!.loadForUser(userId),
        _budgetProvider!.loadForUser(userId),
        _rulesProvider!.loadForUser(userId),
      ]);
    } catch (_) {
      if (mounted && generation == _generation) setState(() => _failed = true);
      return;
    }
    if (!mounted || generation != _generation || _lastUserId != userId) return;
    await context.read<CaptureProvider?>()?.switchProfile(userId);
    if (!mounted || generation != _generation || _lastUserId != userId) return;
    setState(() => _readyUser = userId);
    final cloud = context.read<CloudSession?>();
    if (cloud != null && cloud.cached && !cloud.signedIn) {
      unawaited(cloud.restore());
    }
    // Scanner recovery is optional. A scanner failure must not block the ledger.
    try {
      await scanner?.initialize();
    } catch (_) {
      if (mounted && generation == _generation) {
        debugPrint('Scanner initialization failed');
      }
    }
  }

  void _retry() {
    final user = _lastUserId;
    if (!_failed || user == null || user != _authProvider?.userId) return;
    setState(() => _failed = false);
    unawaited(_loadUserData(user));
  }

  @override
  void dispose() {
    _authProvider?.removeListener(_onAuthChanged);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Provider<_ProfileLoad>.value(
      value: _ProfileLoad(_readyUser, _failed ? _retry : null),
      child: widget.child,
    );
  }
}

class _ProfileLoad {
  const _ProfileLoad(this.readyUser, this.retry);
  final String? readyUser;
  final VoidCallback? retry;
}

// Contrôler l'accès aux écrans selon l'authentification.
class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();

    if (!auth.isInitialized) {
      return Scaffold(
        body: Center(
          child: AppMotion.reduced(context)
              ? Text(context.tr('Chargement…'))
              : CircularProgressIndicator(
                  semanticsLabel: context.tr('Chargement…'),
                ),
        ),
      );
    }

    if (auth.isAuthenticated) {
      final load = context.watch<_ProfileLoad?>();
      if (load != null && load.readyUser != auth.userId) {
        return Scaffold(
          body: SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: load.retry == null
                    ? Text(context.tr('Chargement…'))
                    : Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.cloud_off_outlined, size: 40),
                          const SizedBox(height: 16),
                          Text(
                            context.tr(
                              'Impossible de charger les données de ce profil.',
                            ),
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 16),
                          FilledButton(
                            onPressed: load.retry,
                            child: Text(context.tr('Réessayer')),
                          ),
                          TextButton(
                            onPressed: auth.isLoading ? null : auth.logout,
                            child: Text(context.tr('Se déconnecter')),
                          ),
                        ],
                      ),
              ),
            ),
          ),
        );
      }
      final scanner = context.watch<PhotoExpenseProvider?>();
      final source = scanner?.recoverySource;
      if (scanner != null &&
          source != null &&
          scanner.expenses.userId == auth.userId) {
        final session = scanner.scanSession;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!context.mounted ||
              scanner.scanSession != session ||
              scanner.recoverySource != source ||
              !auth.isAuthenticated) {
            return;
          }
          scanner.consumeRecovery();
          openScanner(context, recovery: source);
        });
      }
      return HomeShell(key: ValueKey(auth.userId));
    }

    return const LoginScreen();
  }
}

class MyApp extends StatefulWidget {
  const MyApp({super.key});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> with WidgetsBindingObserver {
  final _messenger = GlobalKey<ScaffoldMessengerState>();
  CoachProvider? _coach;
  Timer? _monthTimer;
  void _scheduleMonth() {
    _monthTimer?.cancel();
    final now = DateTime.now();
    _monthTimer = Timer(
      DateTime(now.year, now.month + 1).difference(now),
      _checkMonth,
    );
  }

  Future<void> _checkMonth() async {
    _scheduleMonth();
    try {
      await context.read<BudgetProvider?>()?.checkMonth();
    } catch (e) {
      debugPrint('Budget renewal failed (${e.runtimeType})');
    }
  }

  int _alerts = 0;

  void _showAlert() {
    final count = _coach?.alerts ?? 0;
    if (count == _alerts) return;
    _alerts = count;
    final conversation = _coach?.conversationId;
    final category = _coach?.categoryAlert == true;
    _messenger.currentState?.showSnackBar(
      SnackBar(
        content: Builder(
          builder: (ctx) => Text(
            ctx.tr(
              category
                  ? 'Seuil de catégorie atteint. Consultez le coach.'
                  : 'Budget du jour dépassé. Consultez le coach.',
            ),
          ),
        ),
        action: SnackBarAction(
          label: 'Coach',
          onPressed: () {
            if (_coach?.conversationId == conversation) {
              _nav.currentState?.push(
                MaterialPageRoute<void>(builder: (_) => const CoachScreen()),
              );
            }
          },
        ),
      ),
    );
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _coach = context.read<CoachProvider?>()?..addListener(_showAlert);
    _scheduleMonth();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_checkMonth());
      context.read<CaptureProvider?>()?.sync();
      _coach?.refresh();
      context.read<CloudSession?>()?.sync();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _coach?.removeListener(_showAlert);
    _monthTimer?.cancel();
    super.dispose();
  }

  bool _showSplash = true;
  final _nav = GlobalKey<NavigatorState>();
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      locale: context.watch<AppLanguage?>()?.locale ?? const Locale('fr'),
      supportedLocales: AppLanguage.locales,
      localizationsDelegates: AppLanguage.delegates,
      scaffoldMessengerKey: _messenger,
      navigatorKey: _nav,
      title: 'FinFloussi',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      themeAnimationDuration: AppMotion.instant,
      builder: (context, child) => ThemeTransition(child: child!),
      darkTheme: AppTheme.dark,
      themeMode: context.watch<ThemeProvider>().mode,
      home: _showSplash
          ? FinFloussiSplashScreen(
              onFinished: () {
                setState(() {
                  _showSplash = false;
                });
              },
            )
          : const AuthGate(),
      onGenerateRoute: onGenerateRoute,
    );
  }
}
