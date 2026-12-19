import 'language.dart';
import 'repositories/cloud_expense_repository.dart';
import 'services/cloud_session.dart';
import 'database/database_helper.dart';

import 'dart:async';

import 'package:smart_expense_ai/photo_expense/android_scan.dart';
import 'package:smart_expense_ai/photo_expense/photo_provider.dart';
import 'package:smart_expense_ai/photo_expense/photo_screen.dart';

import 'package:smart_expense_ai/coach/provider.dart';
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
import 'providers/budget_provider.dart';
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
  final coachSettings = labs.coach ? CoachSettingsProvider(storage) : null;
  await coachSettings?.load();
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
        ChangeNotifierProvider(create: (_) => BudgetProvider()),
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
              remote: labs.coachOnline ? OnlineCoach.configured() : null,
            ),
          ),
        ],
        ChangeNotifierProvider(
          lazy: false,
          create: (context) => CloudSession(
            context.read<AuthProvider>(),
            repository,
            context.read<ExpenseProvider>(),
            context.read<BudgetProvider>(),
            context.read<RulesProvider>(),
            context.read<CoachProvider?>(),
          )..loadDemoPayments(),
        ),
        if (labs.walletCapture)
          ChangeNotifierProvider(
            lazy: false,
            create: (context) => CaptureProvider(
              featureEnabled: labs.walletCapture,
              service: MethodChannelNotificationCaptureService(),
              expenses: context.read<ExpenseProvider>(),
              rules: context.read<RulesProvider>(),
              storage: storage,
            )..initialize(),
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

    if (userId == null) {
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
        _expenseProvider!.loadForUser(userId),
        _budgetProvider!.loadForUser(userId),
        _rulesProvider!.loadForUser(userId),
      ]);
      // La purge du scanner nécessite la liste complète du compte actif.
      if (mounted &&
          scanner != null &&
          generation == _generation &&
          _lastUserId == userId) {
        await scanner.initialize();
      }
    } catch (e) {
      debugPrint('Erreur synchronisation utilisateur : $e');
    }
  }

  @override
  void dispose() {
    _authProvider?.removeListener(_onAuthChanged);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return widget.child;
  }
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
      return const HomeShell();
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
  int _alerts = 0;

  void _showAlert() {
    final count = _coach?.alerts ?? 0;
    if (count == _alerts) return;
    _alerts = count;
    _messenger.currentState?.showSnackBar(
      SnackBar(
        content: Builder(
          builder: (ctx) =>
              Text(ctx.tr('Budget du jour dépassé. Consultez le coach.')),
        ),
      ),
    );
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _coach = context.read<CoachProvider?>()?..addListener(_showAlert);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      context.read<CaptureProvider?>()?.sync();
      _coach?.refresh();
      context.read<CloudSession?>()?.sync();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _coach?.removeListener(_showAlert);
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
