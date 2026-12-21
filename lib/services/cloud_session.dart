import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../coach/online.dart';
import '../coach/provider.dart';
import '../providers/auth_provider.dart';
import '../providers/budget_provider.dart';
import '../providers/expense_provider.dart';
import '../providers/rules_provider.dart';
import '../repositories/cloud_expense_repository.dart';
import '../repositories/user_repository.dart';
import 'server_client.dart' if (dart.library.io) 'server_client_io.dart';

class CloudSession extends ChangeNotifier {
  CloudSession(
    this.auth,
    this.store,
    this.expenses,
    this.budgets,
    this.rules,
    this.coach, {
    this.clientFactory = serverClient,
    this.clearProfileFiles,
  }) {
    timer = Timer.periodic(const Duration(seconds: 30), (_) => sync());
  }
  final AuthProvider auth;
  final CloudExpenseRepository store;
  final ExpenseProvider expenses;
  final BudgetProvider budgets;
  final RulesProvider rules;
  final CoachProvider? coach;
  final http.Client Function() clientFactory;
  final Future<void> Function(String user)? clearProfileFiles;
  late final Timer timer;
  String? _token;
  String? _owner;
  bool _premium = false;
  SharedPreferences? _preferences;
  static const _vault = FlutterSecureStorage();
  static const _key = 'cloud_session_v1';

  Future<void> _persist(String? bearer) async {
    try {
      if (bearer == null) {
        await _vault.delete(key: _key);
      } else {
        await _vault.write(
          key: _key,
          value: jsonEncode({
            'user': _owner,
            'endpoint': OnlineCoach.endpointUri().toString(),
            'token': bearer,
          }),
        );
      }
    } on Exception {
      // Devices without a usable keychain can still sign in for this run.
      debugPrint('Secure session storage unavailable');
    }
  }

  Future<void> restore() async {
    final user = auth.userId;
    if (!cached || busy || signedIn) return;
    try {
      final raw = await _vault.read(key: _key);
      if (raw == null) return;
      final saved = jsonDecode(raw) as Map<String, dynamic>;
      final bearer = saved['token'];
      if (saved['user'] != user ||
          saved['endpoint'] != OnlineCoach.endpointUri()?.toString() ||
          bearer is! String ||
          bearer.isEmpty) {
        return;
      }
      final prefs = await SharedPreferences.getInstance();
      if (auth.userId != user || busy || signedIn) return;
      _preferences = prefs;
      _needsConsent = prefs.getBool('localOnly:$user') != false;
      _owner = user;
      _token = bearer;
      await sync();
    } on Exception {
      // The local profile remains available without secure storage.
      debugPrint('Could not restore cloud session');
    }
  }

  Future<void> loadDemoPayments() async {
    _preferences = await SharedPreferences.getInstance();
    notifyListeners();
  }

  bool _needsConsent = false;
  bool get signedIn => _owner == auth.userId && _token != null;
  bool get premium => cached
      ? signedIn && _premium
      : auth.userId != null &&
            _preferences?.getBool('demoPremium:${auth.userId}') == true;
  bool get needsConsent => signedIn && premium && _needsConsent;
  DateTime? get lastSync {
    if (!cached) return null;
    final value = _preferences?.getInt('lastSync:${auth.userId}');
    return value == null ? null : DateTime.fromMillisecondsSinceEpoch(value);
  }

  bool busy = false;
  String status = 'Reconnectez-vous pour synchroniser';
  // Only the online coach needs access to a bearer outside this class.
  String? get token => signedIn && premium ? _token : null;
  bool get cached => auth.userId?.startsWith('cloud:') == true;

  Future<void> _flush() =>
      Future.wait([expenses.saved, budgets.saved, rules.saved]);

  Future<Row> analyzeReceipt(Uint8List jpeg) async {
    final bearer = token;
    if (bearer == null) throw StateError('Premium requis');
    final data = await _post('receipt', {'image': base64Encode(jpeg)}, bearer);
    if (token != bearer) throw StateError('Session terminée');
    return data;
  }

  Future<String> transcribeVoice(Uint8List pcm, String language) async {
    final bearer = token;
    if (bearer == null) throw StateError('Premium requis');
    final data = await _post('voice', {
      'audio': base64Encode(pcm),
      'language': language,
    }, bearer);
    if (token != bearer) throw StateError('Session terminée');
    return (data['text'] as String).trim();
  }

  Future<Row> _post(String path, Row body, [String? bearer]) async {
    final uri = OnlineCoach.endpointUri();
    if (uri == null) throw StateError('Serveur Cloud non configuré.');
    final client = clientFactory();
    try {
      final request = http.Request('POST', uri.resolve(path))
        ..followRedirects = false
        ..headers.addAll({
          'Content-Type': 'application/json',
          if (bearer != null) 'Authorization': 'Bearer $bearer',
        })
        ..bodyBytes = utf8.encode(jsonEncode(body));
      late final http.Response response;
      try {
        response = await client
            .send(request)
            .then(http.Response.fromStream)
            .timeout(
              Duration(
                seconds: switch (path) {
                  'login' || 'register' => 75,
                  'receipt' || 'voice' => 40,
                  _ => 15,
                },
              ),
            );
      } on Exception {
        throw const ServerUnavailable();
      }
      if (response.statusCode == 401 && path == 'login') {
        throw const LoginRejected();
      }
      if (response.statusCode == 409) {
        throw StateError(
          'Cet e-mail est déjà utilisé. Connectez-vous à votre compte.',
        );
      }
      if (response.statusCode == 404) {
        throw StateError(
          path == 'demo-payment'
              ? 'La simulation de paiement est désactivée sur ce serveur.'
              : 'Cette fonctionnalité est indisponible sur le serveur.',
        );
      }
      if (response.statusCode == 401 || response.statusCode == 403) {
        if (bearer != null && bearer == _token) {
          if (response.statusCode == 401) {
            _forget();
            await _persist(null);
          } else {
            await _setPlan(_owner!, false);
          }
        }
        throw StateError(
          response.statusCode == 403
              ? 'Abonnement Premium requis.'
              : 'Identifiants incorrects ou session expirée.',
        );
      }
      if (response.statusCode == 429) {
        throw StateError('Trop de demandes. Réessayez dans une minute.');
      }
      if (response.statusCode != 200) throw const FormatException();
      return jsonDecode(utf8.decode(response.bodyBytes)) as Row;
    } finally {
      client.close();
    }
  }

  Future<bool> connect(
    String email,
    String password,
    Future<bool?> Function(bool premium) consent, {
    bool register = false,
  }) async {
    if (busy) return false;
    busy = true;
    notifyListeners();
    String? pendingToken;
    try {
      final source = auth.userId;
      final users = UserRepository(databaseHelper: store.store);
      late final Row login;
      try {
        login = await _post(register ? 'register' : 'login', {
          'email': email.trim().toLowerCase(),
          'password': password,
        });
      } catch (error) {
        if (!register &&
            !cached &&
            (error is LoginRejected || error is ServerUnavailable) &&
            await users.findByEmail(email) != null &&
            auth.userId == source &&
            await auth.login(email: email, password: password)) {
          return true;
        }
        rethrow;
      }
      pendingToken = login['token'] as String;
      final user = 'cloud:${login['id']}';
      final paid = login['premium'] == true;
      if (cached && user != source) {
        throw StateError('Déconnectez-vous avant de changer de compte.');
      }
      await _flush();
      String? copy;
      final local = source ?? 'local';
      final existing = await users.findById(user);
      if (!cached && existing == null && await store.hasData(local)) {
        final answer = await consent(paid);
        if (answer == null) {
          return false;
        }
        if (answer) copy = local;
      }
      if (auth.userId != source) return false;
      await store.prepare(user, login['email'] as String, copy);
      final prefs = await SharedPreferences.getInstance();
      if (auth.userId != source) return false;
      _preferences = prefs;
      // A missing preference is not consent. Importing into a paid profile
      // already included a specific prompt about sending data to the server.
      _needsConsent =
          existing == null || prefs.getBool('localOnly:$user') != false;
      if (paid &&
          copy != null &&
          await prefs.setBool('localOnly:$user', false)) {
        _needsConsent = false;
      }
      await _setPlan(user, paid);
      if (auth.userId != source) return false;
      await auth.activate(user);
      _owner = user;
      _token = pendingToken;
      pendingToken = null;
      await _persist(_token);
      status = paid && !needsConsent
          ? 'Synchronisation en attente'
          : 'Données sur cet appareil';
    } finally {
      if (pendingToken != null) unawaited(_revoke(pendingToken));
      busy = false;
      notifyListeners();
    }
    if (premium && !needsConsent) unawaited(sync());
    return true;
  }

  Future<void> simulatePayment() async {
    final user = auth.userId;
    if (user == null || (cached && !signedIn) || busy || premium) {
      throw StateError('Vérifiez le statut du compte et réessayez.');
    }
    busy = true;
    notifyListeners();
    try {
      if (!cached) {
        final prefs = _preferences ??= await SharedPreferences.getInstance();
        if (auth.userId != user ||
            !await prefs.setBool('demoPremium:$user', true)) {
          throw StateError('Impossible d’enregistrer le paiement simulé.');
        }
        return;
      }
      final bearer = _token!;
      final receipt = await _post('demo-payment', {
        'amountMad': 29,
        'method': 'demo-card',
        'confirm': true,
      }, bearer);
      if (!signedIn ||
          _token != bearer ||
          'cloud:${receipt['id']}' != _owner ||
          receipt['premium'] != true ||
          receipt['simulated'] != true) {
        throw StateError('Paiement non confirmé. Actualisez votre profil.');
      }
      await _setPlan(_owner!, true);
      status = 'Premium activé · données sur cet appareil';
    } finally {
      busy = false;
      notifyListeners();
    }
  }

  Future<void> _setPlan(String user, bool paid) async {
    _premium = paid;
    if (!paid) {
      coach?.setOnline(null);
      _needsConsent = true;
      await (await SharedPreferences.getInstance()).setBool(
        'localOnly:$user',
        true,
      );
    }
  }

  Future<void> allowSync() => _setSyncEnabled(true);
  Future<void> pauseSync() => _setSyncEnabled(false);

  Future<void> _setSyncEnabled(bool enabled) async {
    if (!signedIn || !premium || busy || enabled != needsConsent) return;
    final user = _owner;
    busy = true;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!await prefs.setBool('localOnly:$user', !enabled)) {
        throw StateError('Consentement non enregistré');
      }
      if (_owner != user || !signedIn || !premium) return;
      _needsConsent = !enabled;
      status = enabled
          ? 'Synchronisation en attente'
          : 'Données sur cet appareil';
    } catch (_) {
      status = 'Impossible de terminer cette action. Réessayez.';
      return;
    } finally {
      busy = false;
      notifyListeners();
    }
    if (enabled) await sync();
  }

  Future<void> sync() async {
    final bearer = signedIn ? _token : null;
    final user = _owner;
    if (busy || bearer == null || user == null) return;
    busy = true;
    status = 'Vérification du compte…';
    notifyListeners();
    try {
      final profile = await _post('profile', {}, bearer);
      if (_token != bearer || !signedIn) return;
      if ('cloud:${profile['id']}' != user) {
        _forget();
        await _persist(null);
        return;
      }
      final paid = profile['premium'] == true;
      if (paid != _premium) await _setPlan(user, paid);
      if (!paid || needsConsent) {
        status = 'Données sur cet appareil';
        return;
      }
      status = 'Synchronisation…';
      await _flush();
      final changes = await store.pending(user);
      if (token != bearer) return;
      final response = await _post('sync', {'changes': changes}, bearer);
      if (token != bearer) return;
      if (await store.merge(
        user,
        changes,
        (response['records'] as List).cast<Row>(),
      )) {
        await Future.wait([
          expenses.refreshFromDisk(user),
          budgets.refreshFromDisk(user),
          rules.refreshFromDisk(user),
        ]);
      }
      final complete = (await store.pending(user)).isEmpty;
      if (token != bearer) return;
      status = complete ? 'Sauvegarde à jour' : 'Modifications en attente';
      if (complete) {
        try {
          await _preferences?.setInt(
            'lastSync:$user',
            DateTime.now().millisecondsSinceEpoch,
          );
        } catch (_) {
          // A failed local timestamp write does not undo a completed sync.
        }
      }
    } catch (_) {
      status = !signedIn
          ? 'Reconnectez-vous pour vérifier votre compte'
          : 'Hors ligne · dernier statut connu';
    } finally {
      busy = false;
      notifyListeners();
    }
  }

  void _forget() {
    _premium = false;
    _needsConsent = false;
    _token = null;
    _owner = null;
    coach?.setOnline(null);
    status = 'Reconnectez-vous pour synchroniser';
  }

  Future<void> disconnect(bool erase) async {
    final user = auth.userId;
    if (!cached || user == null) return;
    if (busy) throw StateError('Opération en cours');
    busy = true;
    notifyListeners();
    try {
      final bearer = _token;
      _forget();
      await _persist(null);
      if (bearer != null) unawaited(_revoke(bearer));
      await _flush();
      if (auth.userId != user) return;
      if (erase) {
        await clearProfileFiles?.call(user);
        if (auth.userId != user) return;
        final prefs = await SharedPreferences.getInstance();
        for (final key in [
          'localOnly:$user',
          'lastSync:$user',
          'started:$user',
          'simpleDashboard:$user',
          'hideAmounts:$user',
          'demoPremium:$user',
          'monthly_bills_v1:$user',
          'wallet_capture_v1:$user',
          'coach_v1:$user',
          'photo_expense_v1.${base64Url.encode(utf8.encode(user))}',
        ]) {
          if (prefs.containsKey(key) && !await prefs.remove(key)) {
            throw StateError('Suppression impossible');
          }
        }
        await store.discard(user);
      }
      if (auth.userId != user) return;
      await auth.logout();
      if (auth.errorMessage != null) throw StateError('Déconnexion impossible');
    } finally {
      busy = false;
      notifyListeners();
    }
  }

  Future<void> _revoke(String bearer) async {
    try {
      await _post('logout', {}, bearer);
    } catch (_) {
      /* Offline sessions expire on the server. */
    }
  }

  @override
  void dispose() {
    timer.cancel();
    super.dispose();
  }
}

class LoginRejected implements Exception {
  const LoginRejected();
}

class ServerUnavailable implements Exception {
  const ServerUnavailable();
}
