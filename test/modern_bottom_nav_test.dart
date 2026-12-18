import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_expense_ai/theme/app_theme.dart';
import 'package:smart_expense_ai/widgets/modern_bottom_nav.dart';

void main() {
  for (final theme in [AppTheme.light, AppTheme.dark]) {
    testWidgets(
      'Sélection, contraste et zones sûres en mode ${theme.brightness}',
      (tester) async {
        var selected = 0;
        await tester.pumpWidget(
          MaterialApp(
            theme: theme,
            home: MediaQuery(
              data: const MediaQueryData(
                padding: EdgeInsets.only(bottom: 34),
                disableAnimations: true,
              ),
              child: StatefulBuilder(
                builder: (context, setState) => Scaffold(
                  bottomNavigationBar: ModernBottomNav(
                    selectedIndex: selected,
                    onDestinationSelected: (i) => setState(() => selected = i),
                    onAdd: () {},
                  ),
                ),
              ),
            ),
          ),
        );
        final fab = find.byType(FloatingActionButton);
        expect(
          tester.widget<FloatingActionButton>(fab).backgroundColor,
          theme.colorScheme.primary,
        );
        expect(
          tester.widget<FloatingActionButton>(fab).foregroundColor,
          theme.colorScheme.onPrimary,
        );
        expect(tester.getCenter(fab).dx, 400);
        expect(tester.getBottomLeft(fab).dy, lessThanOrEqualTo(600 - 34));
        expect(find.bySemanticsLabel('Ajouter une dépense'), findsOneWidget);
        for (final name in [
          'Accueil',
          'Dépenses',
          'Statistiques',
          'Paramètres',
        ]) {
          final tab = find.byTooltip(name);
          expect(tester.getSize(tab).shortestSide, greaterThanOrEqualTo(48));
          await tester.tap(tab);
          await tester.pump();
          expect(
            tester.getSemantics(find.bySemanticsLabel(name)),
            isSemantics(isSelected: true, isButton: true, hasTapAction: true),
          );
          final pill = tester.widget<AnimatedContainer>(
            find.descendant(of: tab, matching: find.byType(AnimatedContainer)),
          );
          expect((pill.decoration as ShapeDecoration).color, AppColors.lime);
          expect(pill.duration, Duration.zero);
        }
      },
    );
  }

  testWidgets(
    'Tab et Entrée suivent l’ordre visuel sans créer un cinquième onglet',
    (tester) async {
      final actions = <String>[];
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            bottomNavigationBar: ModernBottomNav(
              selectedIndex: 0,
              onDestinationSelected: (i) => actions.add('$i'),
              onAdd: () => actions.add('ajout'),
            ),
          ),
        ),
      );
      for (var i = 0; i < 5; i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pumpAndSettle();
      }
      expect(actions, ['0', '1', 'ajout', '2', '3']);
    },
  );

  testWidgets(
    'Les commandes restent accessibles à 150 % et 200 % sur petit écran',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 640);
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      for (final scale in [1.5, 2.0]) {
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.dark,
            home: Scaffold(
              bottomNavigationBar: ModernBottomNav(
                selectedIndex: 1,
                onDestinationSelected: (_) {},
                onAdd: () {},
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        for (final name in [
          'Accueil',
          'Dépenses',
          'Ajouter une dépense',
          'Statistiques',
          'Paramètres',
        ]) {
          expect(find.byTooltip(name).hitTestable(), findsOneWidget);
          expect(find.bySemanticsLabel(name), findsOneWidget);
        }
        expect(tester.takeException(), isNull);
      }
    },
  );
}
