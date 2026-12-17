import 'package:flutter/material.dart';
import 'package:smart_expense_ai/photo_expense/photo_screen.dart';

import 'package:smart_expense_ai/models/expense.dart';
import 'package:smart_expense_ai/screens/expenses_form_screen.dart';

class ExpenseDraft {
  const ExpenseDraft(this.expense);
  final Expense expense;
}

// Application route names.
class Routes {
  static const String home = '/';
  static const String form = '/form';
}

// Generates routes for the application.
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

    default:
      return null;
  }
}
