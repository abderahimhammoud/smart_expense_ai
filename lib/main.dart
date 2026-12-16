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
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      context.read<CaptureProvider?>()?.sync();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  bool _showSplash = true;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'FinFloussi',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: context.watch<ThemeProvider?>()?.mode ?? ThemeMode.system,
      home: _showSplash
          ? FinFloussiSplashScreen(
              onFinished: () => setState(() => _showSplash = false),
            )
          : const HomeShell(),
      onGenerateRoute: onGenerateRoute,
    );
  }
}
