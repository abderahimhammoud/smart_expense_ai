import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:smart_expense_ai/models/expense.dart';
import 'package:smart_expense_ai/providers/budget_provider.dart';
import 'package:smart_expense_ai/providers/expense_provider.dart';
import 'package:smart_expense_ai/screens/stats_screen.dart';
import 'package:smart_expense_ai/widgets/expense_tile.dart';
import 'package:smart_expense_ai/screens/home_shell.dart';
import 'package:smart_expense_ai/services/statistics_period.dart';
import 'package:smart_expense_ai/theme/app_theme.dart';
import 'package:smart_expense_ai/utils/formatters.dart';
import 'package:smart_expense_ai/widgets/expense_donut_chart.dart';
import 'package:smart_expense_ai/widgets/period_comparison_card.dart';
import 'package:smart_expense_ai/widgets/statistics_summary_card.dart';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:smart_expense_ai/photo_expense/photo_provider.dart';
import 'package:smart_expense_ai/photo_expense/ocr.dart';
import 'package:smart_expense_ai/providers/rules_provider.dart';
import 'package:smart_expense_ai/services/storage_service.dart';
import 'package:smart_expense_ai/wallet_capture/capture_provider.dart';

import 'fixtures/fake_capture_service.dart';
import 'fixtures/photo_expense_fixtures.dart' as photo;
import 'fixtures/wallet_notifications.dart' as wallet;
import 'photo_provider_test.dart' show FakeFiles, Memory;

void main() {
  final now = DateTime.now();
  final entry = Expense(
    id: '1',
    description: 'Bus',
    amountMad: 75,
    category: 'Transport',
    date: now,
  );
  late ExpenseProvider expenses;
  late BudgetProvider budgets;
  Future<void> open(
    WidgetTester t, {
    bool shell = false,
    bool dark = false,
    bool reduced = false,
    List<Expense>? initial,
  }) async {
    expenses = ExpenseProvider(initial: initial ?? [entry]);
    budgets = BudgetProvider();
    await t.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: expenses),
          ChangeNotifierProvider.value(value: budgets),
        ],
        child: MaterialApp(
          theme: dark ? AppTheme.dark : AppTheme.light,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: reduced),
            child: child!,
          ),
          home: shell ? const HomeShell() : const StatsScreen(),
        ),
      ),
    );
    await t.pumpAndSettle();
  }

  Future<void> tap(WidgetTester t, Finder f) async {
    await t.ensureVisible(f);
    await t.pumpAndSettle();
    await t.tap(f);
    await t.pumpAndSettle();
  }

  PeriodStats summary(WidgetTester t) =>
      t.widget<StatisticsSummaryCard>(find.byType(StatisticsSummaryCard)).stats;
  test(
    'Le mois en cours ne se compare pas aux jours futurs du mois précédent',
    () {
      final day = DateTime(2026, 3, 10);
      final month = StatisticsPeriod.calendar(PeriodKind.month, day);
      final items = [
        entry.copyWith(date: day),
        entry.copyWith(id: '2', date: DateTime(2026, 2, 10, 23), amountMad: 50),
        entry.copyWith(id: '3', date: DateTime(2026, 2, 11), amountMad: 150),
      ];
      final previous = PeriodStats(month.shift(-1), items, day);
      final stats = PeriodStats(month, items, day);
      expect(stats.points.map((p) => p.upcoming), [
        false,
        false,
        true,
        true,
        true,
      ]);
      expect(stats.comparison(previous), (
        current: 75.0,
        baseline: 50.0,
        days: 10,
      ));
      expect(previous.total, 200);
      expect(
        PeriodStats(
          month,
          items,
          DateTime(2026, 4),
        ).comparison(previous).baseline,
        200,
      );
    },
  );

  testWidgets(
    'La simulation ouvre uniquement les dépenses de la catégorie et de la période',
    (t) async {
      await open(
        t,
        initial: [
          entry,
          entry.copyWith(
            id: '2',
            description: 'Pain',
            category: 'Alimentation',
            amountMad: 40,
          ),
          entry.copyWith(
            id: '3',
            description: 'Fruits',
            category: 'Alimentation',
            date: DateTime(now.year, now.month - 1),
          ),
        ],
      );
      await tap(
        t,
        find.descendant(
          of: find.byType(ExpenseDonutChart),
          matching: find.text('Alimentation'),
        ),
      );
      await tap(t, find.text('15 %'));
      expect(
        find.textContaining('Économie estimée : 6,00 MAD'),
        findsOneWidget,
      );
      await tap(t, find.text('Voir les dépenses'));
      expect(t.widget<ExpenseTile>(find.byType(ExpenseTile)).expense.id, '2');
      await t.pageBack();
      await t.pumpAndSettle();
      expect(summary(t).total, 115);
      expect(
        find.textContaining('Économie estimée : 6,00 MAD'),
        findsOneWidget,
      );
    },
  );

  testWidgets('Le rapport copié contient les totaux sans les descriptions', (
    t,
  ) async {
    String? copied;
    final messenger = t.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') {
        copied = call.arguments['text'] as String;
      }
      return null;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
    );
    await open(t);
    await tap(t, find.byTooltip('Rapport de dépenses'));
    expect(copied, isNull);
    await tap(t, find.text('Copier le rapport'));
    expect(copied, contains('Transport · 75,00 MAD'));
    expect(copied, contains(summary(t).period.dates));
    expect(copied, isNot(contains('Bus')));
  });
  testWidgets(
    'Actualisation directe après confirmation Scanner et import Wallet',
    (t) async {
      await open(t, initial: []);
      final files = FakeFiles();
      final scanner = PhotoExpenseProvider(
        enabled: true,
        expenses: expenses,
        rules: RulesProvider(),
        storage: Memory(),
        picker: files,
        files: files,
        ocr: FakeTextRecognizerService(photo.clean),
        clock: () => photo.today,
      );
      await scanner.initialize();
      addTearDown(scanner.dispose);
      await scanner.configure(auto: false);
      final result = (await scanner.scan(ScanSource.camera))!;
      await scanner.finish(result, result.expense.copyWith(date: now));
      await t.pumpAndSettle();
      expect(summary(t).total, 39.5);
      SharedPreferences.setMockInitialValues({});
      final service = FakeNotificationCaptureService();
      final capture = CaptureProvider(
        featureEnabled: true,
        service: service,
        expenses: expenses,
        rules: RulesProvider(),
        storage: StorageService(),
        clock: () => now,
      );
      await capture.initialize();
      addTearDown(capture.dispose);
      await capture.configure(enable: true);
      service.queue.add(wallet.notice(wallet.paid, at: now));
      await capture.sync();
      await t.pumpAndSettle();
      expect(summary(t).total, 64.5);
      expect(summary(t).expenses, hasLength(2));
    },
  );
  testWidgets(
    'Actualisation après ajout, correction, suppression, restauration et budget',
    (t) async {
      await open(t, initial: []);
      expect(find.text('Aucune dépense enregistrée.'), findsOneWidget);
      expenses.add(entry);
      await t.pumpAndSettle();
      expect(summary(t).total, 75);
      expect(find.byType(PieChart), findsOneWidget);
      expenses.update(entry.copyWith(amountMad: 90));
      await t.pumpAndSettle();
      expect(summary(t).total, 90);
      await tap(t, find.text('Comparer'));
      budgets.setLimit(monthKey(now), 100);
      await t.pumpAndSettle();
      expect(find.textContaining('80 à 100 %'), findsOneWidget);
      budgets.setLimit(monthKey(now), 50);
      await t.pumpAndSettle();
      expect(find.textContaining('dépassé'), findsOneWidget);
      expenses.delete('1');
      await t.pumpAndSettle();
      expect(summary(t).total, 0);
      expect(find.byType(PieChart), findsNothing);
      expenses.add(entry);
      await t.pumpAndSettle();
      expect(summary(t).total, 75);
    },
  );
  testWidgets(
    'Histogramme, sélection clavier, courbe et réduction des animations',
    (t) async {
      await open(t, reduced: true);
      expect(find.byType(LineChart), findsNothing);
      await tap(t, find.text('Tendances'));
      expect(
        t.widget<LineChart>(find.byType(LineChart)).duration,
        Duration.zero,
      );
      await tap(t, find.byTooltip('Histogramme'));
      expect(find.byType(BarChart), findsOneWidget);
      final first = find.text('1–7');
      await tap(t, first);
      expect(
        find.text(
          '${formatDate(DateTime(now.year, now.month))} – ${formatDate(DateTime(now.year, now.month, 7))}',
        ),
        findsOneWidget,
      );
      final next = find.text('8–14');
      Focus.of(t.element(next)).requestFocus();
      await t.pump();
      await t.sendKeyEvent(LogicalKeyboardKey.enter);
      await t.pumpAndSettle();
      expect(
        find.text(
          '${formatDate(DateTime(now.year, now.month, 8))} – ${formatDate(DateTime(now.year, now.month, 14))}',
        ),
        findsOneWidget,
      );
      await tap(t, find.byTooltip('Courbe'));
      expect(find.byType(LineChart), findsOneWidget);
    },
  );
  testWidgets(
    'Catégorie supplémentaire, classement, sélection et retour au total',
    (t) async {
      await open(
        t,
        initial: [
          entry,
          entry.copyWith(id: '2', category: 'Livres', amountMad: 25),
        ],
      );
      final chart = find.byType(ExpenseDonutChart);
      expect(t.widget<ExpenseDonutChart>(chart).categories.map((e) => e.key), [
        'Transport',
        'Livres',
      ]);
      expect(
        find.descendant(
          of: chart,
          matching: find.byType(LinearProgressIndicator),
        ),
        findsNWidgets(2),
      );
      await tap(t, find.descendant(of: chart, matching: find.text('Livres')));
      expect(find.text('25 %'), findsOneWidget);
      await tap(t, find.text('Afficher le total'));
      expect(find.text('Afficher le total'), findsNothing);
    },
  );
  testWidgets(
    'Navigation mensuelle, période vide et comparaison indépendante',
    (t) async {
      await open(t);
      await tap(t, find.byTooltip('Période précédente'));
      expect(summary(t).period.start, DateTime(now.year, now.month - 1));
      expect(find.text('Aucune dépense pour cette période.'), findsOneWidget);
      await tap(t, find.byTooltip('Période suivante'));
      expect(summary(t).total, 75);
      await tap(t, find.text('Comparer'));
      final card = find.byType(PeriodComparisonCard);
      final reference = StatisticsPeriod.calendar(
        PeriodKind.month,
        DateTime(now.year, now.month - 3),
      );
      t.widget<PeriodComparisonCard>(card).changeA(reference);
      await t.pumpAndSettle();
      expect(
        t.widget<PeriodComparisonCard>(card).a.period.start,
        reference.start,
      );
      expect(summary(t).total, 75);
      await tap(t, find.text('Semaine'));
      expect(summary(t).points.length, 7);
      await tap(t, find.text('Année'));
      expect(summary(t).points.length, 12);
    },
  );
  testWidgets('Onglet Statistiques conserve la période et la représentation', (
    t,
  ) async {
    await open(t, shell: true);
    await tap(t, find.byTooltip('Statistiques'));
    await tap(t, find.text('Année'));
    await tap(t, find.text('Tendances'));
    await tap(t, find.byTooltip('Histogramme'));
    await tap(t, find.byTooltip('Accueil'));
    await tap(t, find.byTooltip('Statistiques'));
    expect(summary(t).period.kind, PeriodKind.year);
    expect(find.byType(BarChart), findsOneWidget);
  });
  for (final dark in [true, false]) {
    testWidgets('320 × 640, texte à 200 %, montant élevé, sombre=$dark', (
      t,
    ) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(320, 640);
      t.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(t.view.reset);
      addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
      await open(
        t,
        dark: dark,
        initial: [entry.copyWith(amountMad: 1234567890.25)],
      );
      await tap(t, find.text('Comparer'));
      await t.ensureVisible(find.text('Analyse automatique'));
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
      expect(find.text('1234567890,25 MAD'), findsWidgets);
    });
  }
}
