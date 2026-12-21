import 'dart:async';
import 'dart:convert';

import 'package:smart_expense_ai/models/budget.dart';
import 'package:smart_expense_ai/repositories/budget_repository.dart';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smart_expense_ai/coach/coach_screen.dart';
import 'package:smart_expense_ai/coach/models.dart';
import 'package:smart_expense_ai/coach/online.dart';
import 'package:smart_expense_ai/coach/provider.dart';
import 'package:smart_expense_ai/coach/settings.dart';
import 'package:smart_expense_ai/services/storage_service.dart';
import 'package:flutter/material.dart';
import 'package:smart_expense_ai/models/savings_goal.dart';
import 'package:smart_expense_ai/coach/intent.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:smart_expense_ai/coach/coach_chat.dart';
import 'package:smart_expense_ai/models/expense.dart';
import 'package:smart_expense_ai/providers/budget_provider.dart';
import 'package:smart_expense_ai/providers/expense_provider.dart';
import 'package:smart_expense_ai/repositories/expense_repository.dart';
import 'package:smart_expense_ai/theme/app_theme.dart';

import 'fixture.dart';

class _Accounts extends ExpenseRepository {
  @override
  Future<List<Expense>> getAll(String userId) async =>
      userId == 'A' ? [item(321, 1)] : [];
}

class _Budgets extends BudgetRepository {
  @override
  Future<List<Budget>> getAll(String userId) async => [
    Budget(month: '2026-04', limitMad: userId == 'A' ? 2200 : 1100),
  ];
}

void main() {
  late CoachProvider coach;
  late ExpenseProvider expenses;
  late BudgetProvider budgets;
  late CoachSettingsProvider settings;
  late List<Completer<http.Response>> calls;
  late List<Object?> bodies;
  void setupCoach() {
    SharedPreferences.setMockInitialValues({});
    calls = [];
    bodies = [];
    expenses = ExpenseProvider(repository: _Accounts());
    budgets = BudgetProvider(repository: _Budgets());
    settings = CoachSettingsProvider(StorageService());
    coach = CoachProvider(
      expenses,
      budgets,
      settings,
      clock: () => now,
      remote: OnlineCoach(
        Uri.https('example.invalid', '/coach'),
        client: MockClient((request) {
          final c = Completer<http.Response>();
          bodies.add(jsonDecode(utf8.decode(request.bodyBytes)));
          calls.add(c);
          return c.future;
        }),
      ),
    );
  }

  void scenario(String name, WidgetTesterCallback run) {
    testWidgets(name, (t) async {
      setupCoach();
      try {
        await run(t);
      } finally {
        await t.pumpWidget(const SizedBox());
        coach.dispose();
      }
    });
  }

  Future<void> open(WidgetTester t, {bool dark = false}) async {
    await t.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: coach),
          ChangeNotifierProvider.value(value: settings),
        ],
        child: MaterialApp(
          theme: dark ? AppTheme.dark : AppTheme.light,
          home: const CoachScreen(),
        ),
      ),
    );
    await t.pumpAndSettle();
  }

  final field = find.descendant(
    of: find.byType(CoachComposer),
    matching: find.byType(TextField),
  );
  final send = find.byWidgetPredicate(
    (w) => w is IconButton && w.tooltip == 'Envoyer',
  );
  Future<void> tap(WidgetTester t, Finder f) async {
    await t.ensureVisible(f);
    await t.pumpAndSettle();
    await t.tap(f);
    await t.pumpAndSettle();
  }

  scenario('Online plan, private local reviews and retry after fallback', (
    t,
  ) async {
    await budgets.saveGoal(
      const SavingsGoal(
        id: '1',
        name: 'Voyage privé',
        target: 10000,
        saved: 2550,
      ),
    );
    await budgets.setCategoryLimit('2026-04', 'Transport', 90);
    expenses.add(item(75, 20));
    coach.refresh();
    coach.setOnline('00000000');
    await open(t);
    await tap(t, find.text('Objectifs d’épargne'));
    expect(coach.messages.last.text, contains('74,50 MAD'));
    await coach.ask(CoachIntentMatcher.limitsQuestion);
    await t.pumpAndSettle();
    expect(coach.messages.last.text, contains('15,00 MAD'));
    expect(calls, isEmpty);
    coach.resetConversation();
    await t.pumpAndSettle();
    await t.tap(find.text('Préparer mon plan du mois'));
    await t.pump();
    expect((bodies.single as Map)['question'], CoachIntentMatcher.planQuestion);
    expect(bodies.single.toString(), isNot(contains('Voyage privé')));
    calls.single.complete(http.Response('', 503));
    await t.pumpAndSettle();
    final retry = find.text('Réessayer en ligne');
    await t.ensureVisible(retry);
    await t.pumpAndSettle();
    await t.tap(retry);
    await t.pump();
    expect(calls.length, 2);
    calls.last.complete(http.Response('{"answer":"Plan OK"}', 200));
    await t.pumpAndSettle();
    expect(coach.messages.last.text, 'Plan OK');
    expect(coach.networkNotice, isNull);
  });
  scenario('Accueil vide, simulation et suggestion hors ligne', (t) async {
    await open(t);
    expect(find.textContaining('Aucune dépense'), findsOneWidget);
    expect(find.text('Définissez un budget mensuel.'), findsOneWidget);
    expect(find.text('Des conseils ?'), findsNothing);
    await tap(t, find.text('Plus de questions'));
    expect(find.text('Des conseils ?'), findsOneWidget);
    await tap(t, find.text('Moins de questions'));
    expect(find.text('Des conseils ?'), findsNothing);
    await tap(t, find.text('Où va mon argent ?'));
    expect(find.text('Analyse locale'), findsOneWidget);
    expect(coach.messages.last.text, 'Aucune dépense ce mois-ci.');
    expect(calls, isEmpty);
  });
  scenario('Send while the keyboard is composing and via IME action', (
    t,
  ) async {
    await open(t);
    await t.showKeyboard(field);
    t.testTextInput.updateEditingValue(
      const TextEditingValue(
        text: 'Taxi',
        composing: TextRange(start: 0, end: 4),
      ),
    );
    await t.pump();
    await tap(t, send);
    expect(coach.messages.first.text, 'Taxi');
    await t.enterText(field, 'Bus');
    await t.testTextInput.receiveAction(TextInputAction.send);
    await t.pumpAndSettle();
    expect(coach.messages.where((m) => m.text == 'Bus'), hasLength(1));
  });
  scenario('Espaces refusés, question multiligne inconnue, copie locale', (
    t,
  ) async {
    await open(t);
    await t.enterText(field, '  ');
    await t.pump();
    expect(t.widget<IconButton>(send).onPressed, isNull);
    await t.enterText(field, 'xyz\nabc');
    await t.pump();
    await t.sendKeyEvent(LogicalKeyboardKey.enter);
    await t.pumpAndSettle();
    expect(coach.messages.first.text, 'xyz\nabc');
    expect(coach.messages.last.text, contains('suggestions'));
    expect(calls, isEmpty);
    String? copied;
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = call.arguments['text'] as String;
        }
        return null;
      },
    );
    await tap(t, find.byTooltip('Copier la réponse'));
    expect(copied, coach.messages.last.text);
  });
  scenario('Annulation puis nouvelle discussion sans perte des charges', (
    t,
  ) async {
    await settings.put(const FixedCost('1', 'Internet', 90));
    await coach.ask('today');
    await open(t);
    final reset = find.byTooltip('Nouvelle conversation');
    await tap(t, reset);
    await tap(t, find.text('Annuler'));
    expect(coach.messages, hasLength(2));
    await tap(t, reset);
    await tap(t, find.text('Effacer les messages'));
    expect(coach.messages, isEmpty);
    expect(settings.costs.single.amountMad, 90);
  });
  scenario('Compte A puis B, brouillon, attente et réponses inversées', (
    t,
  ) async {
    await expenses.loadForUser('A');
    await coach.ask('secret A');
    coach.setOnline('00000000');
    await open(t);
    await t.enterText(field, 'question A');
    await t.pump();
    await t.tap(send);
    await t.pump();
    await t.enterText(field, 'brouillon A');
    await t.pump();
    expect(find.textContaining('En attente'), findsOneWidget);
    expect(coach.pendingQuestion?.text, 'question A');
    await coach.ask('double');
    await t.pump();
    expect(calls, hasLength(1));
    expenses.clearUser();
    await expenses.loadForUser('B');
    await t.pump();
    expect(find.textContaining(' A'), findsNothing);
    expect(coach.online, isFalse);
    expect(coach.context.current, isEmpty);
    expect(coach.messages, isEmpty);
    expect(t.widget<TextField>(field).controller!.text, isEmpty);
    coach.setOnline('00000000');
    final second = coach.ask('question B');
    await t.pump();
    calls.last.complete(http.Response('{"answer":"pour B"}', 200));
    await second;
    calls.first.complete(http.Response('{"answer":"pour A"}', 200));
    await t.pumpAndSettle();
    expect(coach.messages.map((m) => m.text), ['question B', 'pour B']);
    expect(find.text('pour A'), findsNothing);
  });

  for (final revoke in [true, false]) {
    scenario(
      revoke
          ? 'Révocation pendant la requête'
          : 'Nouvelle discussion pendant la requête',
      (t) async {
        coach.setOnline('00000000');
        final result = coach.ask('today');
        await t.pump();
        if (revoke) {
          coach.setOnline(null);
        } else {
          coach.resetConversation();
        }
        calls.single.complete(http.Response('{"answer":"ancienne"}', 200));
        await result;
        expect(coach.pendingQuestion, isNull);
        expect(coach.messages, isEmpty);
        expect(coach.online, !revoke);
      },
    );
  }
  scenario('Fermeture pendant une requête et échec avec repli local', (
    t,
  ) async {
    coach.setOnline('00000000');
    await open(t);
    final result = coach.ask('today');
    await t.pump();
    await t.pumpWidget(const SizedBox());
    calls.single.complete(http.Response('', 503));
    await result;
    expect(coach.messages.first.text, 'today');
    expect(coach.lastSource, Source.offline);
    expect(coach.networkNotice, isNotNull);
    expect(t.takeException(), isNull);
  });
  scenario('Calculs actualisés et réponses passées stables', (t) async {
    final e = item(70, 2);
    budgets.setLimit('2026-04', 500);
    expenses.add(e);
    await coach.ask('État du budget');
    expect(coach.info.remaining, 430);
    expenses.update(e.copyWith(amountMad: 90));
    await coach.ask('today');
    expect(coach.info.remaining, 410);
    expenses.delete(e.id);
    await coach.ask('today');
    expect(coach.info.remaining, 500);
    expenses.add(e);
    budgets.setLimit('2026-04', 700);
    await coach.ask('today');
    expect(coach.info.remaining, 630);
    budgets.delete('2026-04');
    await coach.ask('today');
    expect(coach.info.limit, isNull);
    expect(coach.messages[1].text, contains('430,00 MAD'));
  });
  scenario(
    'Changement de compte pendant le calcul différé et le consentement',
    (t) async {
      await expenses.loadForUser('A');
      await open(t);
      await tap(t, find.text('Coach en ligne · OpenAI'));
      expect(find.text('Activer'), findsOneWidget);
      await t.pump();
      coach.refresh();
      await coach.ask('today');
      expenses.clearUser();
      await expenses.loadForUser('B');
      await t.pumpAndSettle();
      expect(find.text('Activer'), findsNothing);
      await tap(t, find.text('Fermer'));
      expect(coach.online, isFalse);
      expect(coach.messages, isEmpty);
      expect(coach.context.current, isEmpty);
      expect(calls, isEmpty);
    },
  );
  for (final dark in [false, true]) {
    scenario(
      'Clavier, texte doublé, conversation longue, contraste sombre $dark',
      (t) async {
        t.view.devicePixelRatio = 1;
        t.view.physicalSize = const Size(320, 640);
        t.view.viewInsets = const FakeViewPadding(bottom: 290);
        t.platformDispatcher.textScaleFactorTestValue = 2;
        t.platformDispatcher.accessibilityFeaturesTestValue =
            const FakeAccessibilityFeatures(disableAnimations: true);
        addTearDown(t.view.reset);
        addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
        addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
        for (int i = 0; i < 12; i++) {
          await coach.ask('x' * 300);
        }
        await open(t, dark: dark);
        expect(find.byType(CoachBubble), findsNWidgets(20));
        expect(send.hitTestable(), findsOneWidget);
        expect(t.takeException(), isNull);
      },
    );
  }

  for (final (status, notice) in [
    (429, 'Limite'),
    (503, 'Serveur'),
    (200, 'illisible'),
  ]) {
    scenario('Repli local explicite · $notice', (t) async {
      coach.setOnline('00000000');
      final result = coach.ask('today');
      await t.pump();
      calls.single.complete(http.Response('', status));
      await result;
      expect(coach.messages, hasLength(2));
      expect(coach.messages.first.text, 'today');
      expect(coach.lastSource, Source.offline);
      expect(coach.networkNotice, contains(notice));
    });
  }
  scenario('Révocation synchrone avant le départ du message', (t) async {
    coach.setOnline('00000000');
    coach.addListener(() {
      if (coach.sending) coach.setOnline(null);
    });
    await coach.ask('today');
    expect(calls, isEmpty);
    expect(coach.pendingQuestion, isNull);
  });
  scenario('Charges mises à jour, payées puis supprimées', (t) async {
    await settings.put(const FixedCost('l', 'Loyer', 250));
    await coach.ask('today');
    expect(coach.info.fixedRemaining, 250);
    await settings.put(const FixedCost('l', 'Loyer', 400));
    await coach.ask('today');
    expect(coach.info.fixedRemaining, 400);
    await settings.setPaid('l', '2026-04', true);
    await coach.ask('today');
    expect(coach.info.fixedRemaining, 0);
    await settings.remove('l');
    await coach.ask('today');
    expect(settings.costs, isEmpty);
  });

  scenario('La requête de B reste indépendante des charges et paiements de A', (
    t,
  ) async {
    await expenses.loadForUser('A');
    await budgets.loadForUser('A');
    await settings.put(const FixedCost('a', 'Charge de A', 330));
    await coach.ask('Question de A');
    coach.setOnline('00000000');
    expenses.clearUser();
    budgets.clearUser();
    await expenses.loadForUser('B');
    await budgets.loadForUser('B');
    await coach.ask('today');
    expect(bodies, isEmpty);
    expect(coach.info.remaining, 770);
    expect(coach.info.leftToday, 70);
    coach.setOnline('11111111');
    Future<void> checkRequest() async {
      final response = coach.ask('État du budget');
      await t.pump();
      expect(bodies.last, {
        'question': 'État du budget',
        'budget': {
          'monthLimit': 1100,
          'spent': 0,
          'spentToday': 0,
          'fixedRemaining': null,
          'remaining': null,
          'leftToday': 100,
          'daysLeft': 11,
          'projection': null,
          'categories': <String, double>{},
        },
      });
      calls.last.complete(http.Response('{"answer":"ok"}', 200));
      await response;
    }

    await checkRequest();
    await settings.setPaid('a', '2026-04', true);
    await checkRequest();
    expect(coach.info.remaining, 1100);
    await settings.remove('a');
    await checkRequest();
    expect(bodies, hasLength(3));
  });
}
