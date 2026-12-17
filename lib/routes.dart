
import 'package:flutter/material.dart';
import 'package:smart_expense_ai/photo_expense/photo_screen.dart';

import 'package:smart_expense_ai/models/expense.dart';
import 'package:smart_expense_ai/models/expense_draft.dart';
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
      final args = settings.arguments;
      if (args is PhotoDraft) {
        return ModalBottomSheetRoute<Expense>(
          settings: settings,
          isScrollControlled: true,
          useSafeArea: true,
          showDragHandle: true,
          builder: (_) => FractionallySizedBox(
            heightFactor: .95,
            child: ExpensesFormScreen(
              expense: args.expense,
              returnDraft: true,
              scan: args.result,
            ),
          ),
        );
      }
      if (args is ExpenseDraft) {
        return MaterialPageRoute<Expense>(
          settings: settings,
          builder: (_) =>
              ExpensesFormScreen(expense: args.expense, returnDraft: true),
        );
      }
      final expense = args as Expense?;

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
