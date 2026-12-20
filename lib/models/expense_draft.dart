import 'expense.dart';

/// An expense being edited before it is committed to the expense list.
class ExpenseDraft {
  const ExpenseDraft(this.expense);

  final Expense expense;
}
