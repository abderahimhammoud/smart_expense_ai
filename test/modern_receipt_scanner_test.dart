import 'dart:async';

import 'package:smart_expense_ai/services/cloud_session.dart';

import 'package:smart_expense_ai/main.dart' show AuthDataSync;
import 'package:smart_expense_ai/providers/auth_provider.dart';
import 'package:smart_expense_ai/providers/budget_provider.dart';
import 'package:smart_expense_ai/models/budget.dart';
import 'package:smart_expense_ai/models/category_rule.dart';
import 'package:smart_expense_ai/repositories/budget_repository.dart';
import 'package:smart_expense_ai/repositories/rules_repository.dart';
import 'package:smart_expense_ai/coach/provider.dart';
import 'package:smart_expense_ai/coach/settings.dart';
import 'package:smart_expense_ai/services/stats_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:smart_expense_ai/photo_expense/photo_screen.dart';
import 'package:smart_expense_ai/photo_expense/photo_provider.dart';
import 'package:smart_expense_ai/photo_expense/ocr.dart';
import 'package:smart_expense_ai/providers/expense_provider.dart';
import 'package:smart_expense_ai/providers/rules_provider.dart';
import 'package:smart_expense_ai/models/expense.dart';
import 'package:smart_expense_ai/repositories/expense_repository.dart';
import 'package:smart_expense_ai/routes.dart';
import 'package:smart_expense_ai/theme/app_theme.dart';
import 'package:smart_expense_ai/services/storage_service.dart';

import 'fixtures/photo_expense_fixtures.dart';
import 'photo_ui_test.dart' show PreviewFiles;
import 'photo_provider_test.dart' show Broken;

class _Plan extends ChangeNotifier implements CloudSession {
  @override
  bool get signedIn => true;
  @override
  bool premium = false;
  void change(bool value) {
    premium = value;
    notifyListeners();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Store extends StorageService {
  final data = <String, String>{};
  @override
  Future<String?> loadString(String key) async => data[key];
  @override
  Future<void> saveString(String key, String value) async {
    data[key] = value;
  }
}

class _Files extends PreviewFiles {
  ScanFailure? failure;
  bool cancel = false;
  final released = <String>[];
  @override
  Future<String?> pickFromGallery() async {
    if (failure != null) throw failure!;
    return cancel ? null : 'ticket';
  }

  @override
  Future<void> release(String path) async {
    released.add(path);
  }
}

class _Slow implements TextRecognizerService {
  final tasks = <Completer<OcrResult>>[];
  @override
  Future<OcrResult> recognize(String imagePath) {
    final c = Completer<OcrResult>();
    tasks.add(c);
    return c.future;
  }
}

class _Repo extends ExpenseRepository {
  final items = <String, List<Expense>>{};
  @override
  Future<List<Expense>> getAll(String userId) async => items[userId] ?? [];
  @override
  Future<void> add(String userId, Expense e) async {
    (items[userId] ??= []).add(e);
  }
}

class _Auth extends AuthProvider {
  String? _id;
  @override
  String? get userId => _id;
  void change(String? value) {
    _id = value;
    notifyListeners();
  }
}

class _Rules extends RulesRepository {
  @override
  Future<List<CategoryRule>> getAll(String userId) async => [];
}

class _Budgets extends BudgetRepository {
  @override
  Future<List<Budget>> getAll(String userId) async => [];
}

void main() {
  late _Files files;
  late _Store store;
  late PhotoExpenseProvider p;
  late ExpenseProvider expenses;
  Future<void> init({TextRecognizerService? ocr, bool account = false}) async {
    files = _Files();
    store = _Store();
    expenses = ExpenseProvider(repository: _Repo());
    if (account) await expenses.loadForUser('A');
    p = PhotoExpenseProvider(
      enabled: true,
      expenses: expenses,
      rules: RulesProvider(),
      storage: store,
      picker: files,
      files: files,
      ocr: ocr ?? FakeTextRecognizerService(clean),
      clock: () => today,
    );
    await p.initialize();
    addTearDown(p.dispose);
  }

  Future<void> open(WidgetTester t, {bool dark = false}) async {
    await t.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: expenses),
          ChangeNotifierProvider.value(value: p),
        ],
        child: MaterialApp(
          theme: dark ? AppTheme.dark : AppTheme.light,
          home: const PhotoExpenseScreen(),
          onGenerateRoute: onGenerateRoute,
        ),
      ),
    );
    await t.pumpAndSettle();
  }

  Future<void> tap(WidgetTester t, String label) async {
    final f = find.text(label).last;
    await t.ensureVisible(f);
    await t.pumpAndSettle();
    await t.tap(f);
    await t.pumpAndSettle();
  }

  testWidgets('AI scan follows plan changes without a free promotion', (
    t,
  ) async {
    await init();
    final plan = _Plan();
    await t.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<CloudSession>(create: (_) => plan),
          ChangeNotifierProvider.value(value: p),
          ChangeNotifierProvider.value(value: expenses),
        ],
        child: const MaterialApp(home: PhotoExpenseScreen()),
      ),
    );
    expect(find.text('Scanner IA · Premium'), findsNothing);
    plan.change(true);
    await t.pumpAndSettle();
    expect(find.text('Scanner IA · Premium'), findsOneWidget);
    expect(find.textContaining('Lecture sur cet appareil'), findsOneWidget);
    await t.tap(find.text('Scanner IA · Premium'));
    await t.pumpAndSettle();
    expect(find.textContaining('Lecture en ligne'), findsOneWidget);
    expect(find.textContaining('OpenAI'), findsOneWidget);
    plan.change(false);
    await t.pumpAndSettle();
    expect(find.text('Scanner IA · Premium'), findsNothing);
  });

  const gallery = 'Importer une image', analyze = 'Analyser le ticket';
  testWidgets('Change a receipt date before quick save and after saving', (
    t,
  ) async {
    await init();
    await open(t);
    await tap(t, gallery);
    await tap(t, analyze);
    await tap(t, '12/12/2026');
    await tap(t, '10');
    await tap(t, 'Valider');
    await tap(t, 'Confirmer l’ajout');
    expect(expenses.all.single.date, DateTime(2026, 12, 10));
    await tap(t, 'Modifier');
    await tap(t, '10/12/2026');
    await tap(t, '9');
    await tap(t, 'Valider');
    await tap(t, 'Enregistrer les modifications');
    expect(expenses.all.single.date, DateTime(2026, 12, 9));
  });

  testWidgets(
    'Review keeps the corrected date when the calendar is cancelled',
    (t) async {
      await init();
      await open(t);
      await tap(t, gallery);
      await tap(t, analyze);
      await tap(t, '12/12/2026');
      await tap(t, '10');
      await tap(t, 'Valider');
      await tap(t, '10/12/2026');
      await tap(t, 'Annuler');
      await tap(t, 'Vérifier la dépense');
      expect(find.text('10/12/2026'), findsWidgets);
      await tap(t, 'Enregistrer');
      expect(expenses.all.single.date, DateTime(2026, 12, 10));
    },
  );
  testWidgets('Plateforme sans scanner, saisie manuelle accessible', (t) async {
    await t.pumpWidget(
      const MaterialApp(
        home: PhotoExpenseScreen(),
        onGenerateRoute: onGenerateRoute,
      ),
    );
    expect(find.textContaining('disponible sur Android'), findsOneWidget);
    expect(find.text(gallery), findsNothing);
  });
  testWidgets('Import annulé puis refusé, sans analyse ni ajout', (t) async {
    await init();
    await open(t);
    expect(files.calls, 0);
    files.cancel = true;
    await tap(t, gallery);
    expect(p.error, isNull);
    files.failure = ScanFailure.denied;
    await tap(t, gallery);
    expect(find.text('Ouvrir les paramètres'), findsOneWidget);
    expect(expenses.all, isEmpty);
  });
  testWidgets('Aperçu, zoom et abandon libèrent le fichier', (t) async {
    await init();
    await open(t);
    await tap(t, gallery);
    await t.tap(find.byTooltip('Agrandir'));
    await t.pumpAndSettle();
    expect(find.byTooltip('Réduire'), findsOneWidget);
    await tap(t, 'Annuler');
    expect(files.released, ['ticket']);
    expect(expenses.all, isEmpty);
  });
  for (final (input, label) in <(OcrResult?, String)>[
    (null, 'Image illisible'),
    (fixture([]), 'Aucun texte détecté'),
    (fixture(['LUNA']), 'Total non détecté'),
    (fixture(['LUNA', 'TOTAL 40', 'TOTAL 41']), 'Montant à préciser'),
    (fixture(['LUNA', 'TOTAL 20 GBP']), 'Devise non convertie'),
  ]) {
    testWidgets('État · $label', (t) async {
      await init(
        ocr: input == null ? Broken() : FakeTextRecognizerService(input),
      );
      await open(t);
      await tap(t, gallery);
      await tap(t, analyze);
      expect(find.textContaining(label), findsWidgets);
      expect(expenses.all, isEmpty);
      if (input != null && input.lines.isNotEmpty) {
        await tap(t, 'Vérifier la dépense');
        expect(
          t
              .widget<TextFormField>(
                find.byKey(const ValueKey('expense-amount')),
              )
              .controller!
              .text,
          isEmpty,
        );
        await tap(t, 'Annuler');
        expect(expenses.all, isEmpty);
      }
    });
  }
  testWidgets(
    'Double validation, historique et suppression sans perte de dépense',
    (t) async {
      await init();
      await open(t);
      await tap(t, gallery);
      await tap(t, analyze);
      expect(find.textContaining('Catégorie suggérée'), findsOneWidget);
      final add = find.text('Confirmer l’ajout');
      await t.ensureVisible(add);
      await t.tap(add);
      await t.tap(add);
      await t.pumpAndSettle();
      expect(expenses.all, hasLength(1));
      final id = expenses.all.single.id;
      expect(p.meta(id)!.source, ScanSource.gallery);
      await t.tap(find.byTooltip('Historique des scans'));
      await t.pumpAndSettle();
      await tap(t, 'Effacer les données de scan');
      await tap(t, 'Annuler');
      expect(p.meta(id), isNotNull);
      await tap(t, 'Effacer les données de scan');
      await tap(t, 'Effacer');
      expect(p.meta(id), isNull);
      expect(expenses.all.single.id, id);
    },
  );
  testWidgets('Deux analyses inversées, seul le second ticket reste visible', (
    t,
  ) async {
    final slow = _Slow();
    await init(ocr: slow);
    await open(t);
    for (int i = 0; i < 2; i++) {
      await tap(t, gallery);
      await t.tap(find.text(analyze));
      await t.pump();
      if (i == 0) {
        await t.ensureVisible(find.text('Ignorer cette analyse'));
        await t.tap(find.text('Ignorer cette analyse'));
        await t.pumpAndSettle();
      }
    }
    slow.tasks.last.complete(clean);
    await t.pumpAndSettle();
    slow.tasks.first.complete(fixture(['SECRET', 'TOTAL 12']));
    await t.pumpAndSettle();
    expect(find.textContaining('39,50 MAD'), findsOneWidget);
    expect(find.textContaining('Secret'), findsNothing);
    expect(expenses.all, isEmpty);
  });
  for (final logout in [true, false]) {
    testWidgets(
      'OCR tardif après ${logout ? "changement de compte" : "fermeture"}',
      (t) async {
        final slow = _Slow();
        await init(ocr: slow, account: true);
        await open(t);
        await tap(t, gallery);
        await t.tap(find.text(analyze));
        await t.pump();
        if (logout) {
          expenses.clearUser();
          await expenses.loadForUser('B');
          await p.initialize();
          await t.pump();
          expect(find.byType(InteractiveViewer), findsNothing);
        } else {
          await t.pumpWidget(const SizedBox());
        }
        slow.tasks.single.complete(clean);
        await t.pumpAndSettle();
        expect(files.released, ['ticket']);
        expect(expenses.all, isEmpty);
        expect(t.takeException(), isNull);
      },
    );
  }
  testWidgets(
    'Session changée dans UI-05, brouillon et OCR masqués immédiatement',
    (t) async {
      await init(account: true);
      await open(t);
      await tap(t, gallery);
      await tap(t, analyze);
      await tap(t, 'Vérifier la dépense');
      expect(find.textContaining('Suggestion : Alimentation'), findsOneWidget);
      await t.enterText(
        find.byKey(const ValueKey('expense-description')),
        'SECRET',
      );
      expenses.clearUser();
      await expenses.loadForUser('B');
      await t.pump();
      expect(find.text('SECRET'), findsNothing);
      expect(find.text('Texte lu'), findsNothing);
      expect(expenses.all, isEmpty);
      await t.pumpWidget(const SizedBox());
    },
  );
  test('Initialisation idempotente et historique séparé par compte', () async {
    await init(account: true);
    await p.configure(keep: true);
    final r = (await p.review(ScanSource.gallery, (_) async => true))!;
    await p.finish(r, r.expense.copyWith(amountMad: 41.50));
    expect(store.data.values.join(), isNot(contains('Pain')));
    expect(p.meta(r.expense.id), isNotNull);
    expenses.clearUser();
    await expenses.loadForUser('B');
    await p.initialize();
    expect(p.keepPhoto, isFalse);
    expect(p.meta(r.expense.id), isNull);
    await p.clear();
    await expenses.loadForUser('A');
    await Future.wait([p.initialize(), p.initialize()]);
    expect(p.meta(r.expense.id), isNotNull);
    expect(p.keepPhoto, isTrue);
    final next = (await p.review(ScanSource.gallery, (_) async => true))!;
    expect(next.duplicate, isTrue);
    expect(p.quickSave(next), isFalse);
    await p.finish(next, null);
    expect(expenses.all.single.amountMad, 41.50);
  });
  for (final dark in [false, true]) {
    testWidgets('Texte 200 %, mouvements réduits, thème sombre $dark', (
      t,
    ) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(320, 640);
      t.platformDispatcher.textScaleFactorTestValue = 2;
      t.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(t.view.reset);
      addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
      addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
      await init();
      await open(t, dark: dark);
      await tap(t, gallery);
      await tap(t, analyze);
      await tap(t, 'Vérifier la dépense');
      t.view.viewInsets = const FakeViewPadding(bottom: 280);
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
    });
  }

  testWidgets('Démarrage après authentification, sans ouvrir le sélecteur', (
    t,
  ) async {
    final auth = _Auth();
    final repo = _Repo();
    final e = ExpenseProvider(repository: repo);
    final rules = RulesProvider(repository: _Rules());
    final picker = _Files();
    final storage = _Store();
    final scanner = PhotoExpenseProvider(
      enabled: true,
      expenses: e,
      rules: rules,
      storage: storage,
      picker: picker,
      ocr: FakeTextRecognizerService(clean),
      files: picker,
    );
    await t.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AuthProvider>.value(value: auth),
          ChangeNotifierProvider.value(value: e),
          ChangeNotifierProvider.value(value: rules),
          ChangeNotifierProvider(
            create: (_) => BudgetProvider(repository: _Budgets()),
          ),
          ChangeNotifierProvider(create: (_) => scanner),
        ],
        child: const AuthDataSync(child: SizedBox()),
      ),
    );
    await t.pump();
    expect(scanner.scannerReady, isFalse);
    expect(storage.data, isEmpty);
    auth.change('A');
    await t.pumpAndSettle();
    expect(scanner.scannerReady, isTrue);
    expect(picker.calls, 0);
    final id = scanner.scanSession;
    auth.change('A');
    await t.pump();
    expect(scanner.scanSession, same(id));
    auth.change(null);
    expect(scanner.scannerReady, isFalse);
    auth.change('B');
    await t.pumpAndSettle();
    expect(scanner.scannerReady, isTrue);
    expect(scanner.scanSession, isNot(same(id)));
  });
  testWidgets(
    'Le scan validé actualise les totaux et le Coach une seule fois',
    (t) async {
      await init();
      final b = BudgetProvider()..setLimit('2026-12', 100);
      final c = CoachProvider(
        expenses,
        b,
        CoachSettingsProvider(store),
        clock: () => today,
      );
      try {
        await open(t);
        await tap(t, gallery);
        await tap(t, analyze);
        await tap(t, 'Confirmer l’ajout');
        await t.pump(const Duration(milliseconds: 350));
        expect(StatsService.total(expenses.all), 39.5);
        expect(c.info.remaining, 60.5);
        await tap(t, 'Scanner un autre ticket');
        expect(find.textContaining('39,50'), findsNothing);
      } finally {
        c.dispose();
      }
    },
  );

  test(
    'Deux devises ou deux prix sans total imposent une saisie en MAD',
    () async {
      final slow = _Slow();
      await init(ocr: slow);
      for (final rows in [
        ['Luna', 'Article 12 USD', 'TOTAL 120 MAD'],
        ['Luna', 'Pain 10', 'Riz 20', 'Marché'],
      ]) {
        final pending = p.review(ScanSource.gallery, (_) async => true);
        await Future<void>.delayed(Duration.zero);
        slow.tasks.last.complete(fixture(rows));
        final r = (await pending)!;
        expect(r.expense.amountMad, 0);
        expect(p.quickSave(r), isFalse);
        await p.finish(r, null);
      }
    },
  );
}
