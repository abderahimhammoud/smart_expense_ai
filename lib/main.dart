
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'theme/app_theme.dart';

import 'screens/home_shell.dart';
import 'screens/login_screen.dart';
import 'screens/finfloussi_splash_screen.dart';

import 'providers/theme_provider.dart';
import 'providers/expense_provider.dart';
import 'providers/budget_provider.dart';
import 'providers/rules_provider.dart';
import 'providers/auth_provider.dart';

import 'services/storage_service.dart';
import 'routes.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final storage = StorageService();
  final mode = await ThemeProvider.loadMode(storage);

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(
          create: (_) => ThemeProvider(
            storage: storage,
            initial: mode,
          ),
        ),
        ChangeNotifierProvider(
          create: (_) => ExpenseProvider(),
        ),
        ChangeNotifierProvider(
          create: (_) => BudgetProvider(),
        ),
        ChangeNotifierProvider(
          create: (_) => RulesProvider(),
        ),
        ChangeNotifierProvider(
          create: (_) => AuthProvider()..initialize(),
        ),
      ],
      child: const AuthDataSync(
        child: MyApp(),
      ),
    ),
  );
}

// Synchroniser les données avec l'utilisateur connecté.
class AuthDataSync extends StatefulWidget {
  final Widget child;

  const AuthDataSync({
    super.key,
    required this.child,
  });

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

      _syncUser(auth.userId);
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
    try {
      await Future.wait([
        _expenseProvider!.loadForUser(userId),
        _budgetProvider!.loadForUser(userId),
        _rulesProvider!.loadForUser(userId),
      ]);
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
      return const Scaffold(
        body: Center(
          child: CircularProgressIndicator(),
        ),
      );
    }

    if (auth.isAuthenticated) {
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

class _MyAppState extends State<MyApp> {
  bool _showSplash = true;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'FinFloussi',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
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
