import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_expense_ai/models/expense.dart';
import 'package:smart_expense_ai/theme/app_theme.dart';
import 'package:smart_expense_ai/utils/formatters.dart';
import 'package:smart_expense_ai/widgets/month_chart.dart';

void main() {
  testWidgets('Chart groups expenses and selects the last partial week', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 640);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark,
        home: Scaffold(
          body: MonthChart(
            expenses: [
              for (final day in [1, 7, 29])
                Expense(
                  id: '$day',
                  description: 'Bus',
                  date: DateTime(2024, 2, day),
                  category: 'Transport',
                  amountMad: 15,
                ),
            ],
          ),
        ),
      ),
    );
    expect(find.text(formatMad(30)), findsOneWidget);
    await tester.tap(find.text('29'));
    await tester.pumpAndSettle();
    expect(find.text(formatMad(15)), findsOneWidget);
    await tester.tap(find.text('8–14'));
    await tester.pumpAndSettle();
    expect(find.text(formatMad(0)), findsOneWidget);
  });
}
