import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:smart_expense_ai/providers/expense_provider.dart';
import 'package:smart_expense_ai/screens/expenses_form_screen.dart';

void main() {
  group('ExpensesFormScreen Widget Tests', () {
    testWidgets(
      'Montant zero affiche une erreur et ne sauvegarde pas la depense',
      (WidgetTester tester) async {
        final provider = ExpenseProvider();

        await tester.pumpWidget(
          ChangeNotifierProvider<ExpenseProvider>.value(
            value: provider,
            child: const MaterialApp(
              home: ExpensesFormScreen(),
            ),
          ),
        );

        // Remplir la description.
        await tester.enterText(
          find.byType(TextFormField).at(0),
          'Courses alimentaires',
        );

        // Saisir un montant égal à zéro.
        await tester.enterText(
          find.byType(TextFormField).at(1),
          '0',
        );

        // Appuyer sur le bouton d'enregistrement.
        await tester.tap(find.byType(ElevatedButton));
        await tester.pumpAndSettle();

        // Vérifier le message de validation.
        expect(
          find.text('Le montant doit être strictement positif'),
          findsOneWidget,
        );

        // Vérifier qu'aucune dépense n'a été enregistrée.
        expect(provider.all, isEmpty);
      },
    );
  });
}
