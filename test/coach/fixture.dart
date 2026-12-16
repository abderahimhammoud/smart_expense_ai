import 'package:smart_expense_ai/models/expense.dart';

final now = DateTime.utc(2026, 4, 20);
Expense item(
  double value,
  int day, {
  String category = 'Transport',
  int month = 4,
}) => Expense(
  id: '$category-$day-$value',
  description: 'Café fictif',
  amountMad: value,
  date: DateTime.utc(2026, month, day),
  category: category,
);
