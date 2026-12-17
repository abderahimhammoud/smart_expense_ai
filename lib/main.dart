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
import 'screens/finfloussi_splash_screen.dart';
import 'data/sample_data.dart';
import 'providers/expense_provider.dart';
import 'providers/budget_provider.dart';
import 'providers/rules_provider.dart';
import 'services/storage_service.dart';
import 'routes.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Service de persistance
  final storage = StorageService();

  // Vérifier si des dépenses ont déjà été enregistrées
  final hasSavedExpenses = await storage.hasSavedExpenses();

  // Charger les données
  final expenses = hasSavedExpenses
      ? await storage.loadExpenses()
      : sampleExpenses;

  final mode = await ThemeProvider.loadMode(storage);
  final budgets = await storage.loadBudgets();
  final userRules = await storage.loadRules();

  // Premier lancement : enregistrer les données d'exemple
  if (!hasSavedExpenses) {
    await storage.saveExpenses(expenses);
  }

  final labs = AiLabsProvider();
  final coachSettings = labs.coach ? CoachSettingsProvider(storage) : null;
  await coachSettings?.load();
  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: labs),
        ChangeNotifierProvider(
          create: (_) => ThemeProvider(storage: storage, initial: mode),
        ),
        ChangeNotifierProvider(
          create: (_) => ExpenseProvider(initial: expenses, storage: storage),
        ),
        ChangeNotifierProvider(
          create: (_) => BudgetProvider(initial: budgets, storage: storage),
        ),
        ChangeNotifierProvider(
          create: (_) =>
              RulesProvider(initialUserRules: userRules, storage: storage),
        ),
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
      child: const MyApp(),
    ),
  );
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
      const SnackBar(
        content: Text('Budget du jour dépassé. Consultez le coach.'),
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
  Future<void> _start() async {
    final p = context.read<PhotoExpenseProvider?>();
    if (p != null) {
      try {
        await p.initialize();
      } catch (_) {
        p.error = ScanFailure.failed;
      }
    }
    if (!mounted) return;
    setState(() => _showSplash = false);
    final pending = p?.pending;
    if (pending != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final ctx = _nav.currentState?.overlay?.context;
        if (ctx != null) openScanner(ctx, recovery: pending);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      scaffoldMessengerKey: _messenger,
      navigatorKey: _nav,
      title: 'FinFloussi',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: context.watch<ThemeProvider?>()?.mode ?? ThemeMode.system,
      home: _showSplash
          ? FinFloussiSplashScreen(onFinished: _start)
          : const HomeShell(),
      onGenerateRoute: onGenerateRoute,
    );
  }
}
