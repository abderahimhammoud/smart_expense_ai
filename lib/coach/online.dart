import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../models/app_category.dart';
import '../services/server_client.dart'
    if (dart.library.io) '../services/server_client_io.dart';
import 'advice.dart';
import 'allowance.dart';

class OnlineCoach {
  OnlineCoach(this.endpoint, {http.Client? client})
    : _client = client ?? serverClient();
  final Uri endpoint;
  final http.Client _client;

  static OnlineCoach? configured() {
    final uri = endpointUri();
    return uri == null ? null : OnlineCoach(uri);
  }

  static Uri? endpointUri() {
    const address = String.fromEnvironment('COACH_URL');
    final android = !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
    if (android && !const bool.hasEnvironment('COACH_URL')) {
      return Uri.parse('https://finfloussi-api.onrender.com/coach');
    }
    if (android && kDebugMode && address.isEmpty) {
      return Uri.parse('http://127.0.0.1:8787/coach');
    }
    final uri = Uri.tryParse(address);
    return uri != null &&
            uri.scheme == 'https' &&
            uri.host.isNotEmpty &&
            uri.userInfo.isEmpty
        ? uri
        : null;
  }

  Future<String> ask(
    String code,
    String question,
    AdviceContext context,
  ) async {
    // Les charges et paiements restent sur l’appareil. Recalculer
    // les agrégats exportables uniquement avec les données du compte.
    final a = AllowanceCalculator.calculate(
      now: context.now,
      expenses: context.current,
      limit: context.info.limit,
    );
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
            // Le serveur attend un solde net de charges. Ces deux valeurs
            // sont inconnues pour ce compte, même si la liste locale est vide.
            'fixedRemaining': null,
            'remaining': null,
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
    if (result.statusCode == 401 || result.statusCode == 403) {
      throw const InvalidCoachCode();
    }
    if (result.statusCode == 429) throw const CoachRateLimit();
    if (result.statusCode != 200) throw const CoachUnavailable();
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

class CoachRateLimit implements Exception {
  const CoachRateLimit();
}

class CoachUnavailable implements Exception {
  const CoachUnavailable();
}
