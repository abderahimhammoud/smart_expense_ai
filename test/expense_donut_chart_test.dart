import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_expense_ai/theme/app_theme.dart';
import 'package:smart_expense_ai/widgets/expense_donut_chart.dart';

void main() {
  Future<void> show(
    WidgetTester tester, {
    ThemeData? theme,
    double total = 300,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: theme ?? AppTheme.light,
        home: Scaffold(
          body: ExpenseDonutChart(
            total: total,
            categories: const [
              MapEntry('Transport', 200),
              MapEntry('Divers', 100),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  for (final theme in [AppTheme.light, AppTheme.dark]) {
    testWidgets(
      'Légende, sélection et retour au total en mode ${theme.brightness}',
      (tester) async {
        await show(tester, theme: theme);
        expect(find.text('300,00 MAD'), findsOneWidget);
        expect(find.text('100,00 MAD · 33,33 %'), findsOneWidget);
        expect(find.text('200,00 MAD · 66,67 %'), findsOneWidget);
        await tester.tap(find.text('Divers'));
        await tester.pumpAndSettle();
        expect(find.text('100,00 MAD'), findsOneWidget);
        expect(find.text('33,33 %'), findsOneWidget);
        final sections = tester
            .widget<PieChart>(find.byType(PieChart))
            .data
            .sections;
        expect(sections.last.radius, greaterThan(sections.first.radius));
        await tester.tap(find.text('Afficher le total'));
        await tester.pumpAndSettle();
        expect(find.text('300,00 MAD'), findsOneWidget);
      },
    );
  }
  testWidgets(
    'Un appui sur le segment sélectionne puis désélectionne la catégorie',
    (tester) async {
      await show(tester);
      final chart = find.byType(PieChart);
      final point =
          tester.getCenter(chart) +
          Offset(tester.getSize(chart).width * .39, 0);
      await tester.tapAt(point);
      await tester.pumpAndSettle();
      expect(find.text('66,67 %'), findsOneWidget);
      await tester.tapAt(point);
      await tester.pumpAndSettle();
      expect(find.text('300,00 MAD'), findsOneWidget);
    },
  );
  testWidgets('Un total nul ne produit ni graphique ni pourcentage', (
    tester,
  ) async {
    await show(tester, total: 0);
    expect(find.byType(PieChart), findsNothing);
    expect(find.textContaining('%'), findsNothing);
    expect(find.text('Aucune dépense pour ce mois.'), findsOneWidget);
  });
  testWidgets('La légende est accessible avec Tab et Entrée', (tester) async {
    await show(tester);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(find.text('66,67 %'), findsOneWidget);
  });
}
