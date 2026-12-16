import 'package:flutter/material.dart';

import 'package:smart_expense_ai/models/expense.dart';
import 'package:smart_expense_ai/screens/expenses_form_screen.dart';

// Application route names.
class Routes {
  static const String home = '/';
  static const String form = '/form';
}

// Generates routes for the application.
Route<dynamic>? onGenerateRoute(RouteSettings settings) {
  switch (settings.name) {
    case Routes.form:
      final expense = settings.arguments as Expense?;

      return MaterialPageRoute(
        settings: settings,
        builder: (_) => ExpensesFormScreen(expense: expense),
      );

    default:
      return null;
  }
}
