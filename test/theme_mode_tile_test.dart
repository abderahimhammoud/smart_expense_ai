import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smart_expense_ai/providers/theme_provider.dart';
import 'package:smart_expense_ai/services/budget_calc.dart';
import 'package:smart_expense_ai/services/storage_service.dart';
import 'package:smart_expense_ai/theme/app_theme.dart';
import 'package:smart_expense_ai/widgets/budget_alert_banner.dart';
import 'package:smart_expense_ai/widgets/budget_progress_card.dart';
import 'package:smart_expense_ai/widgets/theme_mode_tile.dart';
import 'package:smart_expense_ai/widgets/summary_card.dart';

Future<void> showTile(
  WidgetTester tester, {
  ThemeMode initial = ThemeMode.system,
}) async {
  SharedPreferences.setMockInitialValues({});
  await tester.pumpWidget(
    ChangeNotifierProvider(
      create: (_) => ThemeProvider(storage: StorageService(), initial: initial),
      child: Builder(
        builder: (context) => MaterialApp(
          theme: AppTheme.light,
          darkTheme: AppTheme.dark,
          themeMode: context.watch<ThemeProvider>().mode,
          home: Scaffold(
            body: ListView(
              padding: const EdgeInsets.all(16),
              children: const [ThemeModeTile()],
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Set<ThemeMode> selection(WidgetTester tester) => tester
    .widget<SegmentedButton<ThemeMode>>(find.byType(SegmentedButton<ThemeMode>))
    .selected;

double contrast(Color a, Color b) {
  final x = a.computeLuminance() + .05;
  final y = b.computeLuminance() + .05;
  return x > y ? x / y : y / x;
}

void main() {
  testWidgets('theme labels keep contrast when switching from dark to light', (
    t,
  ) async {
    await showTile(t, initial: ThemeMode.dark);
    await t.tap(find.text('Clair'));
    await t.pumpAndSettle();
    final colors = AppTheme.light.colorScheme;
    for (final label in ['Clair', 'Sombre', 'Système', 'Apparence']) {
      final rich = t.widget<RichText>(
        find.descendant(of: find.text(label), matching: find.byType(RichText)),
      );
      final ink = rich.text.style!.color!;
      final background = label == 'Clair'
          ? colors.secondaryContainer
          : colors.surface;
      expect(
        contrast(ink, background),
        greaterThanOrEqualTo(4.5),
        reason: label,
      );
    }
  });
  testWidgets(
    'Le total des statistiques reste lisible avec la couleur principale',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.dark,
          home: const Scaffold(
            body: SummaryCard(
              title: 'Total général',
              value: '150,00 MAD',
              icon: Icons.account_balance_wallet,
              color: AppTheme.primaryColor,
            ),
          ),
        ),
      );
      final card = tester.widget<Material>(
        find
            .descendant(of: find.byType(Card), matching: find.byType(Material))
            .first,
      );
      final value = tester.widget<Text>(find.text('150,00 MAD'));
      expect(
        contrast(value.style!.color!, card.color!),
        greaterThanOrEqualTo(4.5),
      );
    },
  );

  testWidgets('Trois modes et une seule sélection restaurée', (tester) async {
    await showTile(tester, initial: ThemeMode.dark);
    for (final label in ['Apparence', 'Clair', 'Sombre', 'Système']) {
      expect(find.text(label), findsOneWidget);
    }
    for (final icon in [
      Icons.light_mode_outlined,
      Icons.dark_mode_outlined,
      Icons.settings_brightness_outlined,
    ]) {
      expect(find.byIcon(icon), findsOneWidget);
    }
    expect(selection(tester), {ThemeMode.dark});
  });

  testWidgets('Clair et sombre forcés, système réactif à la luminosité', (
    tester,
  ) async {
    final dispatcher = tester.platformDispatcher;
    addTearDown(dispatcher.clearPlatformBrightnessTestValue);
    dispatcher.platformBrightnessTestValue = Brightness.dark;
    await showTile(tester);
    Brightness current() =>
        Theme.of(tester.element(find.byType(ThemeModeTile))).brightness;
    Future<void> select(
      String label,
      ThemeMode mode,
      Brightness expected,
    ) async {
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
      expect(selection(tester), {mode});
      expect(current(), expected);
      expect(await StorageService().loadString('theme_mode'), mode.name);
      expect(tester.takeException(), isNull);
    }

    expect(current(), Brightness.dark);
    await select('Clair', ThemeMode.light, Brightness.light);
    dispatcher.platformBrightnessTestValue = Brightness.light;
    await tester.pumpAndSettle();
    await select('Sombre', ThemeMode.dark, Brightness.dark);
    await select('Système', ThemeMode.system, Brightness.light);
    dispatcher.platformBrightnessTestValue = Brightness.dark;
    await tester.pumpAndSettle();
    expect(current(), Brightness.dark);
    await select('Clair', ThemeMode.light, Brightness.light);
  });

  for (final (size, scale) in [
    (const Size(320, 640), 1.0),
    (const Size(360, 640), 1.0),
    (const Size(430, 932), 1.0),
    (const Size(800, 360), 1.5),
    (const Size(320, 640), 1.5),
    (const Size(360, 640), 1.5),
    (const Size(932, 430), 1.0),
  ]) {
    testWidgets('Sélecteur accessible $size × $scale', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = size;
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await showTile(tester);
      for (final (label, mode) in [
        ('Clair', ThemeMode.light),
        ('Sombre', ThemeMode.dark),
        ('Système', ThemeMode.system),
      ]) {
        final target = find.text(label);
        await tester.ensureVisible(target);
        await tester.pumpAndSettle();
        expect(target.hitTestable(), findsOneWidget);
        await tester.tap(target);
        await tester.pumpAndSettle();
        expect(selection(tester), {mode});
        expect(tester.takeException(), isNull);
      }
    });
  }

  for (final (status, spent, message, icon) in [
    (
      BudgetStatus.none,
      0.0,
      'Aucun budget défini pour ce mois.',
      Icons.account_balance_wallet_outlined,
    ),
    (BudgetStatus.ok, 50.0, 'Budget maîtrisé', Icons.check_circle_outline),
    (
      BudgetStatus.warning,
      85.0,
      'Attention au budget',
      Icons.warning_amber_rounded,
    ),
    (BudgetStatus.exceeded, 120.0, 'Budget dépassé', Icons.error_outline),
  ]) {
    testWidgets('Contraste et repères du budget sombre $status', (
      tester,
    ) async {
      final info = BudgetCalc.calculate(
        limit: status == BudgetStatus.none ? null : 100,
        spent: spent,
      );
      expect(info.status, status);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.dark,
          home: Scaffold(
            body: ListView(
              children: [
                BudgetProgressCard(budgetInfo: info),
                BudgetAlertBanner(budgetInfo: info),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text(message), findsOneWidget);
      final card = tester.widget<Material>(
        find
            .descendant(of: find.byType(Card), matching: find.byType(Material))
            .first,
      );
      final color = tester.widget<Icon>(find.byIcon(icon).first).color!;
      expect(contrast(color, card.color!), greaterThanOrEqualTo(3));
      if (info.hasBudget) {
        final bar = tester.widget<LinearProgressIndicator>(
          find.byType(LinearProgressIndicator),
        );
        expect(
          contrast(
            bar.color!,
            Color.alphaBlend(bar.backgroundColor!, card.color!),
          ),
          greaterThanOrEqualTo(3),
        );
      }
      if (status == BudgetStatus.exceeded || status == BudgetStatus.warning) {
        final title = find.text(
          status == BudgetStatus.exceeded ? 'Budget dépassé !' : 'Attention !',
        );
        final banner = find.byType(BudgetAlertBanner);
        final box = tester.widget<Container>(
          find.descendant(of: banner, matching: find.byType(Container)),
        );
        final background = (box.decoration! as BoxDecoration).color!;
        expect(contrast(color, background), greaterThanOrEqualTo(3));
        for (final text in tester.widgetList<RichText>(
          find.descendant(of: banner, matching: find.byType(RichText)),
        )) {
          expect(
            contrast(text.text.style!.color!, background),
            greaterThanOrEqualTo(4.5),
          );
        }
        expect(title, findsOneWidget);
        if (info.isExceeded) expect(color, AppTheme.dark.colorScheme.error);
      }
      expect(tester.takeException(), isNull);
    });
  }
}
