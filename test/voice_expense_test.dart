import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:smart_expense_ai/models/category_rule.dart';
import 'package:smart_expense_ai/providers/expense_provider.dart';
import 'package:smart_expense_ai/services/voice_expense.dart';
import 'package:smart_expense_ai/services/cloud_session.dart';
import 'package:smart_expense_ai/widgets/category_picker_grid.dart';
import 'package:smart_expense_ai/widgets/quick_actions.dart';

class _Premium extends ChangeNotifier implements CloudSession {
  @override
  String? token = 'premium';
  int uploads = 0;

  @override
  Future<String> transcribeVoice(Uint8List pcm, String language) async {
    uploads++;
    expect(language, 'fr');
    expect(pcm.length, 32000);
    return 'Taxi 35 dirhams';
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  final now = DateTime(2026, 1, 1);
  test('French voice handles decimals, note, rules and previous year', () {
    final draft = VoiceExpense.parse(
      'J’ai payé 25,50 dirhams pour le taxi hier.',
      now: now,
    );
    expect(draft.amount, '25,50');
    expect(draft.note, 'taxi');
    expect(draft.category, 'Transport');
    expect(draft.date, DateTime(2025, 12, 31));
    expect(
      VoiceExpense.parse('taxi vingt-cinq dirhams', now: now).amount,
      '25',
    );
    expect(
      VoiceExpense.parse(
        '15 DH Atlas',
        now: now,
        rules: const [
          CategoryRule(keyword: 'atlas', category: 'Études', isUser: true),
        ],
      ).category,
      'Études',
    );
  });
  test('English and Arabic speech', () {
    final lunch = VoiceExpense.parse(
      'I spent thirty five dirhams on lunch today',
      now: now,
    );
    expect(lunch.note, 'lunch');
    expect(lunch.category, 'Alimentation');
    expect(lunch.amount, '35');
    expect(lunch.date, now);
    final ride = VoiceExpense.parse('تاكسي ٢٥٫٥٠ درهم أمس', now: now);
    expect(ride.amount, '25.50');
    expect(ride.note, 'تاكسي');
    expect(ride.category, 'Transport');
    expect(ride.date, DateTime(2025, 12, 31));
    expect(VoiceExpense.parse('طاكسي خمسة وعشرين درهم', now: now).amount, '25');
  });
  test('Darija transcripts recognize a taxi yesterday and coffee today', () {
    final taxi = VoiceExpense.parse('طاكسي خمسة وعشرين درهم البارح', now: now);
    expect(taxi.amount, '25');
    expect(taxi.category, 'Transport');
    expect(taxi.date, DateTime(2025, 12, 31));
    final coffee = VoiceExpense.parse('قهوة ١٢ درهم اليوم', now: now);
    expect(coffee.amount, '12');
    expect(coffee.note, 'قهوة');
    expect(coffee.category, 'Alimentation');
    expect(coffee.date, now);
  });
  test('No invented amount for unclear or unsupported speech', () {
    for (final input in [
      'un café',
      'taxi',
      '0 dh',
      '-5 dirhams',
      '25 euros',
      '5 taxi 30 café',
      '200000 MAD',
      '12.555',
      'one hundred dollars',
    ]) {
      expect(VoiceExpense.parse(input, now: now).amount, isNull, reason: input);
    }
  });

  const channel = MethodChannel('finfloussi/voice');
  final amount = find.byKey(const ValueKey('expense-amount'));
  final note = find.byKey(const ValueKey('expense-description'));
  Future<ExpenseProvider> start(
    WidgetTester t,
    Future<Object?> Function(MethodCall) respond, {
    _Premium? session,
  }) async {
    final messenger = t.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, respond);
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    final expenses = ExpenseProvider();
    await t.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: expenses),
          if (session != null)
            ChangeNotifierProvider<CloudSession>.value(value: session),
        ],
        child: const MaterialApp(home: Scaffold(body: QuickActions())),
      ),
    );
    await t.tap(find.text('Voix'));
    await t.pumpAndSettle();
    return expenses;
  }

  testWidgets('Offline dictation stays open past 3s until Stop', (t) async {
    final result = Completer<String>();
    final calls = <String>[];
    await start(t, (call) async {
      calls.add(call.method);
      if (call.method == 'stop') {
        result.complete('Taxi 25 dirhams hier');
        return null;
      }
      return result.future;
    });
    await t.pump(const Duration(seconds: 8));
    expect(find.text('0:08'), findsOneWidget);
    expect(calls, ['dictate']);
    await t.tap(find.text('Arrêter'));
    await t.pumpAndSettle();
    expect(calls, ['dictate', 'stop']);
    expect(t.widget<TextFormField>(amount).controller!.text, '25');
    expect(t.widget<TextFormField>(note).controller!.text, 'Taxi');
  });

  testWidgets(
    'Premium records without Android dictation and waits for consent',
    (t) async {
      final session = _Premium();
      final recording = Completer<Uint8List>();
      final calls = <String>[];
      final expenses = await start(t, (call) async {
        calls.add(call.method);
        if (call.method == 'stop') {
          recording.complete(Uint8List(32000));
          return null;
        }
        return recording.future;
      }, session: session);
      expect(calls, ['record']);
      expect(find.textContaining('Vous décidez ensuite'), findsOneWidget);
      await t.tap(find.text('Arrêter'));
      await t.pumpAndSettle();
      expect(calls, ['record', 'stop']);
      expect(find.textContaining('OpenAI'), findsOneWidget);
      expect(session.uploads, 0);
      await t.tap(find.text('Envoyer'));
      await t.pumpAndSettle();
      expect(session.uploads, 1);
      expect(t.widget<TextFormField>(amount).controller!.text, '35');
      expect(expenses.all, isEmpty);
    },
  );

  testWidgets(
    'Premium can discard a recording and dictate again before sending',
    (t) async {
      final session = _Premium();
      var recordings = 0;
      await start(t, (call) async {
        if (call.method == 'record') recordings++;
        return Uint8List(32000);
      }, session: session);
      await t.tap(find.text('Dictez à nouveau'));
      await t.pumpAndSettle();
      expect(recordings, 2);
      expect(session.uploads, 0);
      await t.tap(find.text('Annuler'));
      await t.pumpAndSettle();
      expect(session.uploads, 0);
    },
  );

  for (final switchAccount in [false, true]) {
    testWidgets(
      'No voice upload after cancel or account switch ($switchAccount)',
      (t) async {
        final session = _Premium();
        await start(t, (call) async => Uint8List(32000), session: session);
        if (switchAccount) session.token = 'different';
        await t.tap(find.text(switchAccount ? 'Envoyer' : 'Annuler'));
        await t.pumpAndSettle();
        expect(session.uploads, 0);
        expect(t.widget<TextFormField>(amount).controller!.text, isEmpty);
      },
    );
  }

  testWidgets('Dashboard voice opens an editable draft, only Save adds it', (
    t,
  ) async {
    final expenses = await start(t, (call) async {
      expect(call.method, 'dictate');
      expect(call.arguments['language'], 'fr-FR');
      return 'Taxi 25 dirhams hier';
    });
    expect(expenses.all, isEmpty);
    expect(t.widget<TextFormField>(amount).controller!.text, '25');
    expect(t.widget<TextFormField>(note).controller!.text, 'Taxi');
    expect(
      t.widget<CategoryPickerGrid>(find.byType(CategoryPickerGrid)).selected,
      'Transport',
    );
    await t.enterText(amount, '27,50');
    await t.tap(find.text('Enregistrer la dépense'));
    await t.pumpAndSettle();
    final saved = expenses.all.single;
    expect(saved.amountMad, 27.50);
    expect(saved.description, 'Taxi');
    final day = DateTime.now();
    expect(saved.date, DateTime(day.year, day.month, day.day - 1));
    expect(saved.category, 'Transport');
  });

  testWidgets(
    'Permission failure allows retry, unclear speech needs an amount',
    (t) async {
      var attempts = 0;
      final expenses = await start(t, (call) async {
        if (attempts++ == 0) throw PlatformException(code: 'permission');
        return 'un café';
      });
      expect(find.textContaining('Autorisez le microphone'), findsOneWidget);
      await t.tap(find.text('Réessayer'));
      await t.pumpAndSettle();
      expect(find.textContaining('Montant incertain'), findsOneWidget);
      expect(t.widget<TextFormField>(amount).controller!.text, isEmpty);
      await t.tap(find.text('Enregistrer la dépense'));
      await t.pumpAndSettle();
      expect(expenses.all, isEmpty);
    },
  );

  testWidgets('A second dictation cannot silently overwrite entered data', (
    t,
  ) async {
    var calls = 0;
    final expenses = await start(
      t,
      (call) async => calls++ == 0 ? 'Taxi 25' : 'Lunch 80',
    );
    await t.tap(find.byTooltip('Dicter une dépense'));
    await t.pumpAndSettle();
    await t.tap(find.text('Annuler'));
    await t.pumpAndSettle();
    expect(t.widget<TextFormField>(amount).controller!.text, '25');
    expect(t.widget<TextFormField>(note).controller!.text, 'Taxi');
    expect(expenses.all, isEmpty);
  });

  testWidgets('Cancel stops the microphone and ignores late recognition', (
    t,
  ) async {
    final pending = Completer<String>();
    var cancelled = false;
    final expenses = await start(t, (call) async {
      if (call.method == 'cancel') {
        cancelled = true;
        return null;
      }
      return pending.future;
    });
    await t.tap(find.text('Annuler'));
    await t.pumpAndSettle();
    pending.complete('Taxi 100');
    await t.pumpAndSettle();
    expect(cancelled, isTrue);
    expect(t.widget<TextFormField>(amount).controller!.text, isEmpty);
    expect(expenses.all, isEmpty);
  });
}
