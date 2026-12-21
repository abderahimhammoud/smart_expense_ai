import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:smart_expense_ai/coach/models.dart';
import 'package:smart_expense_ai/coach/online.dart';
import 'package:smart_expense_ai/coach/provider.dart';
import 'package:smart_expense_ai/coach/settings.dart';
import 'package:smart_expense_ai/providers/expense_provider.dart';
import 'package:smart_expense_ai/providers/budget_provider.dart';
import 'package:smart_expense_ai/services/storage_service.dart';

import 'fixture.dart';

void main() {
  test('Android uses Render for coach and account routes by default', () {
    final coach = OnlineCoach.endpointUri();
    expect(coach, Uri.parse('https://finfloussi-api.onrender.com/coach'));
    expect(
      coach!.resolve('login'),
      Uri.parse('https://finfloussi-api.onrender.com/login'),
    );
  }, skip: const bool.hasEnvironment('COACH_URL'));

  CoachProvider setup(MockClientHandler handler) {
    final c = CoachProvider(
      ExpenseProvider(initial: [item(125, 1)]),
      BudgetProvider()..setLimit('2026-04', 2000),
      CoachSettingsProvider(StorageService()),
      clock: () => now,
      remote: OnlineCoach(
        Uri.parse('https://example.test/coach'),
        client: MockClient(handler),
      ),
    );
    addTearDown(c.dispose);
    return c;
  }

  test(
    'local until paired, sends only current question and aggregates',
    () async {
      int calls = 0;
      final c = setup((request) async {
        calls++;
        final data = jsonDecode(utf8.decode(request.bodyBytes));
        expect(data['question'], 'Économiser ?');
        expect(data['budget']['categories']['Transport'], 125);
        expect(request.body, isNot(contains('fictif')));
        expect(request.body, isNot(contains('private')));
        return http.Response.bytes(utf8.encode('{"answer":"Épargne"}'), 200);
      });
      await c.ask('private');
      expect(calls, 0);
      c.setOnline('12345678');
      await c.ask('Économiser ?');
      expect(c.lastSource, Source.online);
      expect(c.messages.last.text, 'Épargne');
      expect(calls, 1);
    },
  );
  test('invalid code switches to local replies', () async {
    final c = setup((_) async => http.Response('', 401))..setOnline('12345678');
    await c.ask('Mon budget ?');
    expect(c.lastSource, Source.offline);
    expect(c.online, isFalse);
    expect(c.networkNotice, isNotNull);
  });
  test('late responses ignored after disconnect', () async {
    final result = Completer<http.Response>();
    final c = setup((_) => result.future)..setOnline('12345678');
    final first = c.ask('Bonjour');
    await c.ask('Double');
    expect(c.sending, isTrue);
    c.setOnline(null);
    result.complete(http.Response('{"answer":"test"}', 200));
    await first;
    expect(c.messages, isEmpty);
    expect(c.sending, isFalse);
  });
}
