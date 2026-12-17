
import 'package:flutter/material.dart';

import 'package:smart_expense_ai/models/expense.dart';
import 'package:smart_expense_ai/screens/expenses_form_screen.dart';
import 'package:smart_expense_ai/screens/login_screen.dart';
import 'package:smart_expense_ai/screens/register_screen.dart';

class Routes {
  static const String home = '/';
  static const String form = '/form';
  static const String login = '/login';
  static const String register = '/register';
}

Route<dynamic>? onGenerateRoute(RouteSettings settings) {
  switch (settings.name) {
    case Routes.form:
      final expense = settings.arguments as Expense?;

      return MaterialPageRoute(
        settings: settings,
        builder: (_) => ExpensesFormScreen(expense: expense),
      );

    case Routes.login:
      return MaterialPageRoute(
        settings: settings,
        builder: (_) => const LoginScreen(),
      );

    case Routes.register:
      return MaterialPageRoute(
        settings: settings,
        builder: (_) => const RegisterScreen(),
      );

    default:
      return null;
  }
}
