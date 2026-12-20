import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:smart_expense_ai/providers/expense_provider.dart';
import 'package:smart_expense_ai/providers/rules_provider.dart';
import 'package:smart_expense_ai/screens/expenses_form_screen.dart';
import 'package:smart_expense_ai/screens/finfloussi_splash_screen.dart';
import 'package:smart_expense_ai/services/budget_calc.dart';
import 'package:smart_expense_ai/theme/app_theme.dart';
import 'package:smart_expense_ai/widgets/budget_progress_card.dart';
import 'package:smart_expense_ai/widgets/category_picker_grid.dart';
import 'package:smart_expense_ai/widgets/financial_overview_card.dart';
import 'package:smart_expense_ai/widgets/modern_bottom_nav.dart';

import 'home_shell_navigation_test.dart' show openShell;

Widget scene(Widget child, {bool reduced = false, double scale = 1}) =>
    MaterialApp(
      theme: AppTheme.light,
      home: MediaQuery(
        data: MediaQueryData(
          disableAnimations: reduced,
          textScaler: TextScaler.linear(scale),
        ),
        child: Scaffold(body: child),
      ),
    );

void main() {
  test('Durées des interactions en millisecondes', () {
    expect(
      [
        AppMotion.instant,
        AppMotion.press,
        AppMotion.fast,
        AppMotion.normal,
        AppMotion.emphasis,
        AppMotion.progress,
        AppMotion.chart,
      ].map((d) => d.inMilliseconds),
      [0, 120, 180, 250, 350, 450, 600],
    );
  });

  testWidgets('Réduction du mouvement dès la première image', (t) async {
    await t.pumpWidget(
      scene(
        BudgetProgressCard(
          budgetInfo: BudgetCalc.calculate(limit: 100, spent: 85),
        ),
        reduced: true,
      ),
    );
    final element = t.element(find.byType(BudgetProgressCard));
    expect(AppMotion.overlay(element), AnimationStyle.noAnimation);
    expect(AppMotion.duration(element, AppMotion.chart), Duration.zero);
    expect(
      t
          .widget<LinearProgressIndicator>(find.byType(LinearProgressIndicator))
          .value,
      .85,
    );
  });

  testWidgets(
    'Réduction activée pendant une progression et changement de budget',
    (t) async {
      Widget card(double spent, bool reduced) => scene(
        BudgetProgressCard(
          budgetInfo: BudgetCalc.calculate(limit: 100, spent: spent),
        ),
        reduced: reduced,
      );
      double? progress() => t
          .widget<LinearProgressIndicator>(find.byType(LinearProgressIndicator))
          .value;
      await t.pumpWidget(card(50, false));
      await t.pump(AppMotion.press);
      expect(progress(), inExclusiveRange(0, .5));
      await t.pumpWidget(card(50, true));
      expect(progress(), .5);
      await t.pumpWidget(card(125, true));
      expect(progress(), 1);
      expect(find.text('Dépassement de 25 MAD'), findsOneWidget);
    },
  );

  for (final reduced in [true, false]) {
    testWidgets('Pression, relâchement et cible intacte · réduit $reduced', (
      t,
    ) async {
      var calls = 0;
      await t.pumpWidget(
        scene(
          FilledButton(onPressed: () => calls++, child: const Text('Ajouter')),
          reduced: reduced,
        ),
      );
      final button = find.byType(FilledButton);
      final bounds = t.getRect(button);
      final finger = await t.startGesture(bounds.center);
      await t.pump(const Duration(milliseconds: 110));
      await t.pump();
      final scale = find.descendant(
        of: button,
        matching: find.byType(AnimatedScale),
      );
      expect(t.widget<AnimatedScale>(scale).scale, reduced ? 1 : .96);
      expect(t.getRect(button), bounds);
      await finger.up();
      expect(calls, 1);
      await t.pumpAndSettle();
      expect(t.widget<AnimatedScale>(scale).scale, 1);
    });
  }

  testWidgets(
    'Les anciennes valeurs disparaissent et le masquage coupe la transition',
    (t) async {
      var hidden = false;
      Widget card(double spent) => scene(
        StatefulBuilder(
          builder: (context, update) => FinancialOverviewCard(
            hidden: hidden,
            onToggle: () => update(() => hidden = !hidden),
            info: BudgetCalc.calculate(limit: 500, spent: spent),
          ),
        ),
      );
      await t.pumpWidget(card(10));
      await t.pumpAndSettle();
      await t.pumpWidget(card(42));
      await t.pump(const Duration(milliseconds: 60));
      expect(find.text('490,00 MAD'), findsNothing);
      expect(find.text('458,00 MAD'), findsOneWidget);
      await t.tap(find.byTooltip('Masquer les montants'));
      await t.pump();
      expect(find.textContaining('MAD'), findsNothing);
      expect(find.text('••••'), findsNWidgets(3));
      await t.pumpWidget(card(50));
      expect(find.textContaining('MAD'), findsNothing);
    },
  );

  testWidgets('Une reconstruction ne rejoue pas une apparition terminée', (
    t,
  ) async {
    await t.pumpWidget(scene(const Reveal(child: Text('Solde'))));
    await t.pump(const Duration(milliseconds: 90));
    final opacity = find.descendant(
      of: find.byType(Reveal),
      matching: find.byType(Opacity),
    );
    expect(t.widget<Opacity>(opacity).opacity, inExclusiveRange(.8, 1));
    await t.pumpWidget(
      scene(const Reveal(child: Text('Solde')), reduced: true),
    );
    expect(t.widget<Opacity>(opacity).opacity, 1);
    await t.pumpAndSettle();
    await t.pumpWidget(scene(const Reveal(child: Text('Solde')), scale: 2));
    expect(t.widget<Opacity>(opacity).opacity, 1);
  });

  testWidgets(
    'Changements rapides d’onglet, recherche conservée et fermeture',
    (t) async {
      await openShell(t);
      void go(int index) => t
          .widget<ModernBottomNav>(find.byType(ModernBottomNav))
          .onDestinationSelected(index);
      go(1);
      await t.pump();
      await t.enterText(find.byType(TextField), 'bus');
      for (final i in [2, 0, 3, 1]) {
        go(i);
        await t.pump(const Duration(milliseconds: 35));
        expect(
          t.widget<ModernBottomNav>(find.byType(ModernBottomNav)).selectedIndex,
          i,
        );
      }
      expect(find.text('bus'), findsOneWidget);
      await t.pumpWidget(const SizedBox());
      await t.pumpAndSettle();
      expect(t.binding.transientCallbackCount, 0);
    },
  );

  testWidgets(
    'Sélections rapides à 200 %, vibration uniquement en cas de changement',
    (t) async {
      final signals = <Object?>[];
      final messenger = t.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'HapticFeedback.vibrate') {
          signals.add(call.arguments);
        }
        return null;
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
      );
      var selected = 'Transport';
      await t.pumpWidget(
        scene(
          StatefulBuilder(
            builder: (_, update) => CategoryPickerGrid(
              selected: selected,
              onChanged: (name) => update(() => selected = name),
            ),
          ),
          scale: 2,
        ),
      );
      for (final name in ['Transport', 'Santé', 'Loisirs']) {
        await t.tap(find.text(name));
        await t.pump(const Duration(milliseconds: 40));
      }
      await t.pumpAndSettle();
      expect(selected, 'Loisirs');
      expect(
        signals.where((s) => s == 'HapticFeedbackType.selectionClick'),
        hasLength(2),
      );
      expect(t.takeException(), isNull);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.android),
  );

  testWidgets(
    'Thèmes successifs sans perte de saisie et sans gris intermédiaire',
    (t) async {
      Widget app(ThemeMode mode) => MaterialApp(
        theme: AppTheme.light,
        darkTheme: AppTheme.dark,
        themeMode: mode,
        themeAnimationDuration: AppMotion.instant,
        builder: (_, child) => ThemeTransition(child: child!),
        home: const Scaffold(body: TextField()),
      );
      await t.pumpWidget(app(ThemeMode.light));
      await t.sendKeyEvent(LogicalKeyboardKey.tab);
      await t.pump();
      expect(
        t.widget<EditableText>(find.byType(EditableText)).focusNode.hasFocus,
        isTrue,
      );
      await t.enterText(find.byType(TextField), 'Trajet');
      for (final mode in [ThemeMode.dark, ThemeMode.light, ThemeMode.dark]) {
        await t.pumpWidget(app(mode));
        await t.pump(const Duration(milliseconds: 75));
        final colors = Theme.of(t.element(find.byType(TextField))).colorScheme;
        expect(
          colors.onSurface,
          mode == ThemeMode.dark ? AppColors.darkInk : AppColors.ink,
        );
        expect(find.text('Trajet'), findsOneWidget);
      }
      await t.pumpAndSettle();
    },
  );

  testWidgets(
    'Introduction interrompue, une seule fin et aucun ticker résiduel',
    (t) async {
      var count = 0;
      final splash = FinFloussiSplashScreen(onFinished: () => count++);
      await t.pumpWidget(scene(splash));
      await t.pump(AppMotion.press);
      expect(count, 0);
      await t.pumpWidget(scene(splash, reduced: true));
      await t.pump(AppMotion.emphasis);
      expect(count, 1);
      await t.pumpWidget(const SizedBox());
      await t.pumpAndSettle();
      expect(t.binding.transientCallbackCount, 0);
    },
  );

  testWidgets('Double soumission pendant la fermeture, un seul ajout', (
    t,
  ) async {
    final expenses = ExpenseProvider();
    await t.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: expenses),
          ChangeNotifierProvider(create: (_) => RulesProvider()),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => const ExpensesFormScreen(),
                  ),
                ),
                child: const Text('Ouvrir'),
              ),
            ),
          ),
        ),
      ),
    );
    await t.tap(find.text('Ouvrir'));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const ValueKey('expense-amount')), '42');
    await t.enterText(find.byKey(const ValueKey('expense-description')), 'Bus');
    final save = t
        .widget<ElevatedButton>(
          find.widgetWithText(ElevatedButton, 'Enregistrer la dépense'),
        )
        .onPressed!;
    save();
    save();
    expect(expenses.all.single.amountMad, 42);
    await t.pumpAndSettle();
    expect(find.text('Dépense enregistrée'), findsOneWidget);
  });
}
