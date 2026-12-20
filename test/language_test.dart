import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smart_expense_ai/language.dart';
import 'package:smart_expense_ai/providers/budget_provider.dart';
import 'package:smart_expense_ai/providers/expense_provider.dart';
import 'package:smart_expense_ai/providers/rules_provider.dart';
import 'package:smart_expense_ai/screens/home_shell.dart';
import 'package:smart_expense_ai/screens/settings_screen.dart';

void main() {
  testWidgets('Search, switch language, persist choice and mirror navigation', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final language = AppLanguage();
    await language.load();
    expect(language.locale, const Locale('fr'));
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: language),
          ChangeNotifierProvider(create: (_) => BudgetProvider()),
          ChangeNotifierProvider(create: (_) => ExpenseProvider()),
          ChangeNotifierProvider(create: (_) => RulesProvider()),
        ],
        child: Consumer<AppLanguage>(
          builder: (context, l, _) => MaterialApp(
            locale: l.locale,
            supportedLocales: AppLanguage.locales,
            localizationsDelegates: AppLanguage.delegates,
            home: const HomeShell(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    Future<void> tap(Finder finder) async {
      await tester.ensureVisible(finder);
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    await tap(find.byTooltip('Paramètres'));
    await tester.enterText(find.byType(TextField), "objectifs d'epargne");
    await tester.pumpAndSettle();
    expect(find.text('Objectifs d’épargne'), findsOneWidget);
    expect(find.text('Règles personnelles'), findsNothing);
    await tester.enterText(find.byType(TextField), 'langue');
    await tester.pumpAndSettle();
    expect(find.text('Budget mensuel'), findsNothing);
    await tap(find.text('Langue de l’application'));
    await tap(find.text('English'));
    expect(find.text('Monthly budget'), findsOneWidget);
    expect(find.byTooltip('Home', skipOffstage: false), findsOneWidget);
    await tap(find.text('App language'));
    await tap(find.text('العربية'));
    expect(find.byTooltip('الرئيسية', skipOffstage: false), findsOneWidget);
    expect(
      Directionality.of(tester.element(find.byType(SettingsScreen))),
      TextDirection.rtl,
    );
    final restored = AppLanguage();
    await restored.load();
    expect(restored.locale, const Locale('ar'));
    await tap(find.text('لغة التطبيق'));
    await tap(find.text('Français'));
    expect(find.byTooltip('Accueil', skipOffstage: false), findsOneWidget);
  });
}
