import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../models/app_category.dart';
import 'advice.dart';

class OnlineCoach {
  OnlineCoach(this.endpoint, {http.Client? client})
    : _client = client ?? http.Client();
  final Uri endpoint;
  final http.Client _client;

  static OnlineCoach? configured() {
    const address = String.fromEnvironment('COACH_URL');
    if (address.isEmpty &&
        kDebugMode &&
        !kIsWeb &&
        defaultTargetPlatform == TargetPlatform.android) {
      return OnlineCoach(Uri.parse('http://127.0.0.1:8787/coach'));
    }
    final uri = Uri.tryParse(address);
    return uri != null &&
            uri.scheme == 'https' &&
            uri.host.isNotEmpty &&
            uri.userInfo.isEmpty
        ? OnlineCoach(uri)
        : null;
  }

  Future<String> ask(
    String code,
    String question,
    AdviceContext context,
  ) async {
    final a = context.info;
    final request = http.Request('POST', endpoint)
      ..followRedirects = false
      ..headers.addAll({
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $code',
      })
      ..bodyBytes = utf8.encode(
        jsonEncode({
          'question': question,
          'budget': {
            'monthLimit': a.limit,
            'spent': a.spentBeforeToday + a.spentToday,
            'spentToday': a.spentToday,
            'fixedRemaining': a.fixedRemaining,
            'remaining': a.limit == null ? null : a.remaining,
            'leftToday': a.limit == null ? null : a.leftToday,
            'daysLeft': a.daysLeft,
            'projection': a.projectedEndOfMonth,
            'categories': {
              for (final entry in context.totals.entries)
                if (AppCategory.names.contains(entry.key))
                  entry.key: entry.value,
            },
          },
        }),
      );
    final result = await _client
        .send(request)
        .then(http.Response.fromStream)
        .timeout(const Duration(seconds: 30));
    if (result.statusCode == 401) throw const InvalidCoachCode();
    if (result.statusCode != 200) throw const FormatException();
    final data = jsonDecode(utf8.decode(result.bodyBytes));
    if (data case {'answer': final String value}
        when value.trim().isNotEmpty && value.length <= 4000) {
      return value.trim();
    }
    throw const FormatException();
  }

  void close() => _client.close();
}

class InvalidCoachCode implements Exception {
  const InvalidCoachCode();
}
