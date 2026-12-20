import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:smart_expense_ai/photo_expense/android_scan.dart';
import 'package:smart_expense_ai/photo_expense/ocr.dart';
import 'package:smart_expense_ai/photo_expense/photo_provider.dart';
import 'package:smart_expense_ai/providers/expense_provider.dart';
import 'package:smart_expense_ai/providers/rules_provider.dart';
import 'package:smart_expense_ai/screens/expenses_screen.dart';
import 'package:smart_expense_ai/widgets/expense_tile.dart';

import 'fixtures/photo_expense_fixtures.dart';
import 'photo_provider_test.dart' show FakeFiles, Memory;

class _Photos extends LocalPhotos {
  String? saved;
  @override
  Future<void> keep(String path, String id) async {
    saved = id;
  }

  @override
  Future<void> release(String path) async {}

  @override
  Future<void> prune(Set<String> ids) async {
    if (!ids.contains(saved)) saved = null;
  }

  @override
  Future<Uint8List?> thumbnail(String id) async => saved == id
      ? base64Decode(
          'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=',
        )
      : null;
}

void main() {
  for (final keep in [true, false]) {
    testWidgets('Receipt viewer respects photo retention ($keep)', (t) async {
      final expenses = ExpenseProvider();
      final photos = PhotoExpenseProvider(
        enabled: true,
        expenses: expenses,
        rules: RulesProvider(),
        storage: Memory(),
        picker: FakeFiles(),
        ocr: FakeTextRecognizerService(clean),
        files: _Photos(),
        clock: () => today,
      );
      await photos.initialize();
      await photos.configure(keep: keep);
      await photos.scan(ScanSource.camera);
      await t.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: expenses),
            ChangeNotifierProvider.value(value: photos),
          ],
          child: const MaterialApp(home: ExpensesScreen()),
        ),
      );
      await t.tap(find.byType(ExpenseTile));
      await t.pumpAndSettle();
      final view = find.text('Voir le ticket');
      expect(view, keep ? findsOneWidget : findsNothing);
      if (!keep) return;
      await t.ensureVisible(view);
      await t.pumpAndSettle();
      await t.tap(view);
      await t.pumpAndSettle();
      expect(find.byType(InteractiveViewer), findsOneWidget);
      await photos.clear();
      await t.pumpAndSettle();
      expect(find.byType(InteractiveViewer), findsNothing);
    });
  }
}
