import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smart_expense_ai/coach/coach_screen.dart';
import 'package:smart_expense_ai/coach/intent.dart';
import 'package:smart_expense_ai/coach/provider.dart';
import 'package:smart_expense_ai/coach/settings.dart';
import 'package:smart_expense_ai/coach/settings_screen.dart';
import 'package:smart_expense_ai/language.dart';
import 'package:smart_expense_ai/photo_expense/photo_provider.dart';
import 'package:smart_expense_ai/photo_expense/photo_screen.dart';
import 'package:smart_expense_ai/providers/budget_provider.dart';
import 'package:smart_expense_ai/providers/expense_provider.dart';
import 'package:smart_expense_ai/providers/rules_provider.dart';
import 'package:smart_expense_ai/services/storage_service.dart';
import 'package:smart_expense_ai/translations.dart';

import 'photo_provider_test.dart' show Broken, FakeFiles, Memory;

void main() {
  test('translated messages keep all parameters', () {
    final pattern = RegExp(r'\{\w+\}');
    Set<String> variables(String value) =>
        pattern.allMatches(value).map((m) => m[0]!).toSet();
    for (final entry in translations.entries) {
      for (final text in [entry.value.$1, entry.value.$2]) {
        expect(variables(text), variables(entry.key), reason: entry.key);
      }
    }
  });
  test(
    'Arabic amounts and all translated suggestions match the intended question',
    () {
      final matcher = CoachIntentMatcher();
      for (final locale in AppLanguage.locales) {
        final language = AppLocale(locale.languageCode);
        for (final question in CoachIntentMatcher.examples) {
          expect(
            matcher.match(language.tr(question)),
            matcher.match(question),
            reason: language.tr(question),
          );
        }
      }
      expect(matcher.match('هل أستطيع شراء شيء بثمن ١٢٫٥ درهم؟').amount, 12.5);
    },
  );
  for (final locale in AppLanguage.locales) {
    testWidgets('scanner, coach and coach settings in ${locale.languageCode}', (
      t,
    ) async {
      SharedPreferences.setMockInitialValues({});
      final tr = AppLocale(locale.languageCode).tr;
      final expenses = ExpenseProvider();
      final settings = CoachSettingsProvider(StorageService());
      final coach = CoachProvider(expenses, BudgetProvider(), settings);

      final files = FakeFiles();
      final scanner = PhotoExpenseProvider(
        enabled: true,
        expenses: expenses,
        rules: RulesProvider(),
        storage: Memory(),
        picker: files,
        ocr: Broken(),
        files: files,
      );
      addTearDown(scanner.dispose);
      await scanner.initialize();
      Future<void> open(Widget screen) async {
        await t.pumpWidget(
          MultiProvider(
            providers: [
              ChangeNotifierProvider(create: (_) => coach, lazy: false),
              ChangeNotifierProvider.value(value: settings),
              ChangeNotifierProvider.value(value: scanner),
              ChangeNotifierProvider.value(value: expenses),
            ],
            child: MaterialApp(
              locale: locale,
              localizationsDelegates: AppLanguage.delegates,
              supportedLocales: AppLanguage.locales,
              home: screen,
            ),
          ),
        );
        await t.pumpAndSettle();
      }

      await open(const PhotoExpenseScreen());
      for (final key in [
        'Scanner un ticket',
        'Prendre une photo',
        'Importer une image',
      ]) {
        expect(find.text(tr(key)), findsWidgets);
      }
      await open(const CoachScreen());
      expect(find.text(tr('Questions suggérées')), findsOneWidget);
      final first = find.text(tr(CoachIntentMatcher.examples.first));
      await t.ensureVisible(first);
      await t.tap(first);
      await t.pumpAndSettle();
      expect(coach.messages.last.text, tr('Définissez un budget mensuel.'));
      await open(const CoachSettingsScreen());
      expect(find.text(tr('Réglages du Coach')), findsOneWidget);
      expect(find.text(tr('Charges fixes')), findsOneWidget);
      await t.tap(find.text(tr('Ajouter une charge')));
      await t.pumpAndSettle();
      expect(find.text(tr('Charge fixe')), findsOneWidget);
      expect(find.text(tr('Enregistrer')), findsOneWidget);
      await t.pumpWidget(const SizedBox());
    });
  }
}
