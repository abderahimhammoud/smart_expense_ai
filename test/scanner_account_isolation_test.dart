import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:smart_expense_ai/models/expense.dart';
import 'package:smart_expense_ai/photo_expense/ocr.dart';
import 'package:smart_expense_ai/photo_expense/photo_provider.dart';
import 'package:smart_expense_ai/photo_expense/photo_screen.dart';
import 'package:smart_expense_ai/providers/expense_provider.dart';
import 'package:smart_expense_ai/providers/rules_provider.dart';
import 'package:smart_expense_ai/repositories/expense_repository.dart';
import 'package:smart_expense_ai/services/storage_service.dart';
import 'package:smart_expense_ai/theme/app_theme.dart';

import 'fixtures/photo_expense_fixtures.dart';
import 'photo_ui_test.dart' show PreviewFiles;

class _Storage extends StorageService {
  final data = <String, String>{};
  @override
  Future<String?> loadString(String key) async => data[key];
  @override
  Future<void> saveString(String key, String value) async {
    data[key] = value;
  }
}

class _Repo extends ExpenseRepository {
  final saved = <String, List<Expense>>{};
  @override
  Future<List<Expense>> getAll(String userId) async => saved[userId] ?? [];
  @override
  Future<void> add(String userId, Expense e) async {
    (saved[userId] ??= []).add(e);
  }
}

class _Picker extends PreviewFiles {
  final released = <String>[];
  Completer<String?>? waiting;
  @override
  Future<String?> pickFromGallery() async {
    calls++;
    return waiting == null ? 'ticket-$calls' : waiting!.future;
  }

  @override
  Future<void> release(String path) async {
    released.add(path);
  }
}

class _Reader implements TextRecognizerService {
  final paths = <String>[];
  Completer<OcrResult>? waiting;
  @override
  Future<OcrResult> recognize(String path) async {
    paths.add(path);
    return waiting == null ? clean : waiting!.future;
  }
}

void main() {
  late ExpenseProvider expenses;
  late _Storage store;
  late _Picker picker;
  late _Reader reader;
  late PhotoExpenseProvider p;
  const gallery = ScanSource.gallery;
  Future<ScanResult> review() async =>
      (await p.review(gallery, (_) async => true))!;
  Future<void> switchTo(String id) async {
    expenses.clearUser();
    await expenses.loadForUser(id);
    await p.initialize();
  }

  Future<void> setup() async {
    expenses = ExpenseProvider(repository: _Repo());
    await expenses.loadForUser('A');
    store = _Storage();
    picker = _Picker();
    reader = _Reader();
    p = PhotoExpenseProvider(
      enabled: true,
      expenses: expenses,
      rules: RulesProvider(),
      storage: store,
      picker: picker,
      files: picker,
      ocr: reader,
      clock: () => today,
    );
    addTearDown(p.dispose);
  }

  test(
    'Retour direct du propriétaire, confirmation unique et historique isolé',
    () async {
      await setup();
      await p.initialize();
      final r = (await p.scan(ScanSource.camera))!;
      expect(expenses.all, isEmpty);
      expect(p.owns(r), isTrue);
      await Future.wait([p.finish(r, r.expense), p.finish(r, r.expense)]);
      expect(expenses.all.single.amountMad, 39.5);
      expect(picker.released, ['fake']);
      await switchTo('B');
      expect(expenses.all, isEmpty);
      expect(p.meta(r.expense.id), isNull);
      await switchTo('A');
      expect(p.meta(r.expense.id), isNotNull);
      expect(expenses.all.single.id, r.expense.id);
      final next = await review();
      expect(next.duplicate, isTrue);
      await p.finish(next, null);
    },
  );
  test('Annulation et remplacement révoquent les anciens brouillons', () async {
    await setup();
    await p.initialize();
    final first = await review();
    await p.finish(first, null);
    await p.finish(first, first.expense);
    final second = await review();
    final third = await review();
    expect(p.owns(second), isFalse);
    await p.finish(second, second.expense);
    expect(expenses.all, isEmpty);
    expect(p.owns(third), isTrue);
    await p.finish(third, third.expense);
    expect(expenses.all.single.id, third.expense.id);
  });
  test('B ne reçoit ni reprise ni confirmation du formulaire de A', () async {
    await setup();
    await p.initialize();
    final draft = await review();
    final key = store.data.keys.single;
    final record = jsonDecode(store.data[key]!) as Map<String, dynamic>;
    store.data[key] = jsonEncode({...record, 'pending': 'camera'});
    await switchTo('B');
    expect(p.recoverySource, isNull);
    expect(p.owns(draft), isFalse);
    await p.finish(draft, draft.expense);
    expect(expenses.all, isEmpty);
    expect(p.meta(draft.expense.id), isNull);
    expect(picker.released, ['ticket-1']);
    await switchTo('A');
    expect(p.recoverySource, ScanSource.camera);
    expect(expenses.all, isEmpty);
    expect(picker.calls, 1);
    expect(reader.paths, ['ticket-1']);
  });
  test(
    'Sélection tardive de A écartée avant aperçu même après retour à A',
    () async {
      await setup();
      await p.initialize();
      final c = picker.waiting = Completer<String?>();
      final pending = p.review(gallery, (_) async => fail('Aperçu obsolète'));
      await Future<void>.delayed(Duration.zero);
      expect(p.pending, gallery);
      await switchTo('B');
      await switchTo('A');
      expect(p.recoverySource, isNull);
      c.complete('ancien');
      expect(await pending, isNull);
      expect(reader.paths, isEmpty);
      expect(picker.released, ['ancien']);
      expect(expenses.all, isEmpty);
    },
  );
  test(
    'OCR de A terminé après la sélection de B ne remplace pas son résultat',
    () async {
      await setup();
      await p.initialize();
      final c = reader.waiting = Completer<OcrResult>();
      final pending = p.review(gallery, (_) async => true);
      await Future<void>.delayed(Duration.zero);
      expect(reader.paths, ['ticket-1']);
      await switchTo('B');
      reader.waiting = null;
      final current = await review();
      c.complete(clean);
      expect(await pending, isNull);
      expect(p.owns(current), isTrue);
      expect(picker.released, ['ticket-1']);
      expect(expenses.all, isEmpty);
      await p.finish(current, null);
    },
  );

  Future<void> open(WidgetTester t) async {
    await t.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: p),
          ChangeNotifierProvider.value(value: expenses),
        ],
        child: MaterialApp(
          theme: AppTheme.dark,
          home: PhotoExpenseScreen(recovery: p.recoverySource),
        ),
      ),
    );
    await t.pumpAndSettle();
  }

  for (final owner in [null, 'A', 'B']) {
    testWidgets(
      'Interruption avec marqueur global $owner, nouvelle sélection obligatoire',
      (t) async {
        await setup();
        String key(String id) =>
            'photo_expense_v1.${base64Url.encode(utf8.encode(id))}';
        store.data[key('A')] = '{"pending":"gallery","history":[]}';
        if (owner != null) store.data['photo_pending_owner'] = key(owner);
        await p.initialize();
        expect(p.recoverySource, gallery);
        expect(jsonDecode(store.data[key('A')]!)['pending'], isNull);
        await open(t);
        expect(find.textContaining('Impossible de reprendre'), findsOneWidget);
        expect(find.text('Du ticket à la dépense'), findsNothing);
        expect(picker.calls, 0);
        expect(reader.paths, isEmpty);
        expect(find.byType(InteractiveViewer), findsNothing);
        expect(expenses.all, isEmpty);
        final button = find.text('Importer une image');
        await t.ensureVisible(button);
        await t.tap(button);
        await t.pumpAndSettle();
        expect(picker.calls, 1);
        expect(find.text('Analyser le ticket'), findsOneWidget);
        expect(find.textContaining('Impossible de reprendre'), findsNothing);
        await t.tap(find.text('Annuler'));
        await t.pumpAndSettle();
        expect(expenses.all, isEmpty);
        expect(picker.released, ['ticket-1']);
      },
    );
  }
  testWidgets(
    'Fermer le scanner pendant le sélecteur libère la nouvelle opération',
    (t) async {
      await setup();
      await p.initialize();
      final c = picker.waiting = Completer<String?>();
      await open(t);
      final button = find.text('Importer une image');
      await t.ensureVisible(button);
      await t.tap(button);
      await t.pump();
      expect(p.busy, isTrue);
      await t.pumpWidget(const SizedBox());
      await t.pump();
      expect(p.busy, isFalse);
      picker.waiting = null;
      final next = await review();
      c.complete('ancien');
      await t.pumpAndSettle();
      expect(reader.paths, ['ticket-2']);
      expect(p.owns(next), isTrue);
      expect(expenses.all, isEmpty);
      await p.finish(next, null);
    },
  );
}
