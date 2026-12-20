import 'package:flutter_test/flutter_test.dart';
import 'package:smart_expense_ai/photo_expense/photo_provider.dart';
import 'package:smart_expense_ai/photo_expense/ocr.dart';
import 'package:smart_expense_ai/providers/expense_provider.dart';
import 'package:smart_expense_ai/providers/rules_provider.dart';
import 'package:smart_expense_ai/services/storage_service.dart';

import 'fixtures/photo_expense_fixtures.dart';

class Memory extends StorageService {
  String? data;
  @override
  Future<String?> loadString(String key) async => data;
  @override
  Future<void> saveString(String key, String value) async {
    data = value;
  }
}

class FakeFiles implements PhotoFiles, ImageSourceService {
  final ids = <String>{};
  int calls = 0;
  @override
  Future<String?> pickFromCamera() async {
    calls++;
    return 'fake';
  }

  @override
  Future<String?> pickFromGallery() async => null;
  @override
  Future<void> keep(String path, String id) async {
    ids.add(id);
  }

  @override
  Future<void> prune(Set<String> live) async {
    ids.retainAll(live);
  }

  @override
  Future<void> release(String path) async {}
}

class Broken implements TextRecognizerService {
  @override
  Future<OcrResult> recognize(String imagePath) async => throw Exception();
}

void main() {
  late ExpenseProvider expenses;
  late FakeFiles files;
  late Memory storage;
  late PhotoExpenseProvider p;
  Future<void> setup({
    OcrResult? input,
    bool enabled = true,
    TextRecognizerService? ocr,
  }) async {
    p = PhotoExpenseProvider(
      enabled: enabled,
      expenses: expenses,
      rules: RulesProvider(),
      storage: storage,
      picker: files,
      ocr: ocr ?? FakeTextRecognizerService(input ?? clean),
      files: files,
      clock: () => today,
    );
    await p.initialize();
  }

  setUp(() async {
    expenses = ExpenseProvider();
    files = FakeFiles();
    storage = Memory();
    await setup();
  });
  const camera = ScanSource.camera;
  test(
    'smart receipt reviews, saves selected rows and flags rescans',
    () async {
      await setup(ocr: Broken());
      Future<ScanResult?> scan() => p.review(
        camera,
        (_) async => true,
        analyze: () async => {
          'currency': 'MAD',
          'totalCents': 1500,
          'items': [
            for (final name in ['Pain', 'Lait'])
              {
                'description': name,
                'category': 'Alimentation',
                'cents': 700,
                'date': null,
              },
          ],
        },
      );
      final result = (await scan())!;
      final batch = result.batch!;
      expect(expenses.all, isEmpty);
      expect(batch.entries.length, 2);
      expect(batch.warnings.length, 2);
      await p.saveSelected(result, {batch.entries.last.id});
      expect(expenses.all.single.description, 'Lait');
      expect(expenses.all.single.amountMad, 7);
      expect(p.meta(expenses.all.single.id)?.status, ScanStatus.confirmed);
      final next = (await scan())!;
      expect(next.batch!.duplicates.single, next.batch!.entries.last.id);
      final row = next.batch!.entries.last;
      final corrected = today.subtract(const Duration(days: 1));
      p.changeBatchDate(next, row, corrected);
      expect(next.batch!.duplicates, isEmpty);
      expect(next.batch!.entries.first.date, today);
      await p.saveSelected(next, {row.id});
      expect(expenses.all.singleWhere((e) => e.id == row.id).date, corrected);
    },
  );
  test(
    'probable duplicate by normalized distance and cent tolerance',
    () async {
      final r = (await p.scan(camera))!;
      await p.clear();
      expenses.update(
        r.expense.copyWith(description: 'Marche Luno', amountMad: 39.51),
      );
      expect((await p.scan(camera))!.duplicate, isTrue);
      expect(expenses.all.length, 1);
    },
  );
  test('stored source survives activity recreation', () async {
    p.dispose();
    storage.data = '{"pending":"gallery","history":[]}';
    await setup();
    expect(p.pending, ScanSource.gallery);
    await p.scan(p.pending!, obtain: () async => 'recovered');
    expect(p.pending, isNull);
    expect(p.meta(expenses.all.single.id)!.source, ScanSource.gallery);
  });
  test('auto save requires a valid expense description', () async {
    await setup(
      input: fixture(['Pain 10', 'Riz 20', 'TOTAL 30', '12/12/2026', 'MERCI']),
    );
    final r = await p.scan(camera);
    expect(r!.meta.status, ScanStatus.needsReview);
    expect(expenses.all, isEmpty);
  });
  test('thresholds', () {
    for (final n in [.5, 50000.0]) {
      expect(shouldSave(.80, n, 'MAD'), isTrue);
    }
    for (final n in [.49, 50000.01]) {
      expect(shouldSave(.80, n, 'MAD'), isFalse);
    }
    expect(shouldSave(.7999, 2, 'MAD'), isFalse);
    expect(shouldSave(.99, 2, 'EUR'), isFalse);
    expect(shouldSave(.99, 2, 'MAD', duplicate: true), isFalse);
    expect(shouldSave(.99, 2, 'MAD', autoSave: false), isFalse);
    expect(similar('étoile', 'etoilx'), isTrue);
  });
  test('cancel and denial', () async {
    expect(await p.scan(ScanSource.gallery), isNull);
    expect(p.error, isNull);
    await p.scan(camera, obtain: () async => throw ScanFailure.denied);
    expect(p.error, ScanFailure.denied);
  });
  test('OCR failure unlocks', () async {
    await setup(ocr: Broken());
    await p.scan(camera);
    expect(p.error, ScanFailure.failed);
    expect(p.busy, isFalse);
  });
  test('empty', () async {
    await setup(input: fixture([]));
    await p.scan(camera);
    expect(p.error, ScanFailure.empty);
  });
  test('missing amount keeps draft', () async {
    await setup(input: fixture(['LUNA', '12/11/2026']));
    final r = (await p.scan(camera))!;
    expect(r.expense.description, 'Luna');
    expect(r.expense.date, DateTime(2026, 11, 12));
    expect(expenses.all, isEmpty);
    await p.finish(r, r.expense.copyWith(amountMad: 20));
    expect(expenses.all.single.amountMad, 20);
  });
  test('auto, no retained photo or raw text, undo', () async {
    final r = (await p.scan(camera))!;
    expect(expenses.all.single.amountMad, 39.5);
    expect(files.ids, isEmpty);
    expect(storage.data, isNot(contains('Pain')));
    p.undo(r.expense.id);
    expect(expenses.all, isEmpty);
    expect(p.meta(r.expense.id), isNull);
  });
  test('rescan after reload and edit', () async {
    final r = (await p.scan(camera))!;
    expenses.update(r.expense.copyWith(description: 'Other'));
    p.dispose();
    await setup();
    expect((await p.scan(camera))!.duplicate, isTrue);
    expect(expenses.all.length, 1);
  });
  test(
    'retain the saved receipt through undo, prune when deletion stands',
    () async {
      await p.configure(keep: true);
      final expense = (await p.scan(camera))!.expense;
      for (final undo in [true, false]) {
        final cleanup = p.retainForUndo(
          expense.id,
          Future<void>.delayed(Duration.zero),
        );
        expenses.delete(expense.id);
        expect(p.meta(expense.id), isNotNull);
        if (undo) expenses.add(expense);
        await cleanup;
        expect(files.ids.contains(expense.id), undo);
        expect(p.meta(expense.id) != null, undo);
      }
    },
  );
  test('opt in and delete', () async {
    await p.configure(keep: true);
    final r = (await p.scan(camera))!;
    expect(files.ids, contains(r.expense.id));
    expenses.delete(r.expense.id);
    await Future<void>.delayed(Duration.zero);
    expect(files.ids, isEmpty);
  });
  test('clear preserves expense', () async {
    await p.configure(keep: true);
    final r = (await p.scan(camera))!;
    await p.clear();
    expect(p.meta(r.expense.id), isNull);
    expect(files.ids, isEmpty);
    expect(expenses.all.length, 1);
  });
  test('flag off', () async {
    await setup(enabled: false);
    await p.scan(camera);
    expect(files.calls, 0);
  });
  test('concurrent tap', () async {
    await Future.wait([p.scan(camera), p.scan(camera)]);
    expect(files.calls, 1);
  });
  test('conversion requires review', () async {
    await setup(
      input: fixture([
        'Luna',
        'Riz 10',
        'Pain 20',
        'TOTAL 30 EUR',
        '12/12/2026',
      ]),
    );
    final r = (await p.scan(camera))!;
    expect(r.expense.amountMad, 330);
    expect(expenses.all, isEmpty);
  });
}
