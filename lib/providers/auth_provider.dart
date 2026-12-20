import 'package:flutter/foundation.dart';

import '../services/auth_service.dart';
import '../services/session_service.dart';
import '../repositories/user_repository.dart';

class AuthProvider extends ChangeNotifier {
  final AuthService _authService;
  final SessionService _sessionService;
  final UserRepository _userRepository;

  String? _userId;
  String? _username;
  String? _name;
  String? _email;
  String firstName = '', lastName = '';
  int? age;
  Uint8List? avatar;

  Future<void> saveProfile(
    String owner,
    String first,
    String last,
    int years,
    Uint8List? image,
  ) async {
    if (owner != userId ||
        first.trim().isEmpty ||
        last.trim().isEmpty ||
        years < 1 ||
        years > 120) {
      throw ArgumentError();
    }
    await _userRepository.saveProfile(
      owner,
      first.trim(),
      last.trim(),
      years,
      image,
    );
    if (owner != userId) return;
    firstName = first.trim();
    lastName = last.trim();
    _name = '$firstName $lastName';
    age = years;
    avatar = image;
    notifyListeners();
  }

  bool _isLoading = false;
  bool _isInitialized = false;
  String? _errorMessage;

  AuthProvider({
    AuthService? authService,
    SessionService? sessionService,
    UserRepository? userRepository,
  }) : _authService = authService ?? AuthService(),
       _sessionService = sessionService ?? SessionService(),
       _userRepository = userRepository ?? UserRepository();

  String? get userId => _userId;
  String? get username => _username;
  String? get name => _name;
  String? get email => _email;

  bool get isAuthenticated => _userId != null;
  bool get isLoading => _isLoading;
  bool get isInitialized => _isInitialized;

  String? get errorMessage => _errorMessage;

  Future<void> initialize() async {
    if (_isInitialized) return;

    _isLoading = true;
    notifyListeners();

    try {
      final id = await _sessionService.getCurrentUserId();

      if (id == null) {
        _clearUser();
      } else {
        final user = await _userRepository.findById(id);

        if (user == null) {
          await _sessionService.clearSession();
          _clearUser();
        } else {
          _setUser(user);
        }
      }

      _errorMessage = null;
    } catch (e) {
      _errorMessage = 'Impossible de restaurer la session.';
      _clearUser();
    } finally {
      _isLoading = false;
      _isInitialized = true;
      notifyListeners();
    }
  }

  Future<void> local() async {
    if (await _userRepository.findById('local') == null) {
      await _userRepository.createUser(
        id: 'local',
        username: 'local:device',
        name: 'Sur cet appareil',
        passwordHash: '',
        passwordSalt: '',
        createdAt: DateTime.now().toIso8601String(),
      );
    }
    await activate('local');
  }

  Future<void> activate(String id) async {
    final user = await _userRepository.findById(id);
    if (user == null) throw StateError('Profil introuvable');
    await _sessionService.saveSession(id);
    _setUser(user);
    _errorMessage = null;
    notifyListeners();
  }

  Future<bool> register({
    required String username,
    required String name,
    required String email,
    required String password,
  }) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final id = await _authService.register(
        username: username,
        name: name,
        email: email,
        password: password,
      );

      final user = await _userRepository.findById(id);

      if (user == null) {
        _errorMessage = 'Compte créé, mais utilisateur introuvable.';
        return false;
      }

      await _sessionService.saveSession(id);

      _setUser(user);
      return true;
    } catch (e) {
      if (e is ArgumentError) {
        _errorMessage = e.message?.toString() ?? 'Données invalides.';
      } else if (e is StateError) {
        _errorMessage = e.message;
      } else {
        _errorMessage = 'Erreur lors de la création du compte.';
      }

      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> login({required String email, required String password}) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final id = await _authService.login(email: email, password: password);

      if (id == null) {
        _errorMessage = 'Email ou password incorrect.';
        return false;
      }

      final user = await _userRepository.findById(id);

      if (user == null) {
        _errorMessage = 'Compte introuvable.';
        return false;
      }

      await _sessionService.saveSession(id);

      _setUser(user);
      return true;
    } catch (e) {
      _errorMessage = 'Erreur lors de la connexion.';
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> logout() async {
    _isLoading = true;
    notifyListeners();

    try {
      await _sessionService.clearSession();
      _errorMessage = null;
    } catch (e) {
      _errorMessage = 'Impossible de supprimer la session.';
    } finally {
      _clearUser();
      _isLoading = false;
      notifyListeners();
    }
  }

  void _setUser(Map<String, Object?> user) {
    _userId = user['id'] as String?;
    _username = user['username'] as String?;
    _name = user['name'] as String?;
    _email = user['email'] as String?;
    if (_userId?.startsWith('cloud:') == true && _name?.contains('@') == true) {
      _email ??= _name;
    }
    final parts = _userId == 'local' || _name?.contains('@') == true
        ? <String>[]
        : (_name ?? '').trim().split(RegExp(r'\s+'));
    firstName = user['first_name'] as String? ?? parts.firstOrNull ?? '';
    lastName = user['last_name'] as String? ?? parts.skip(1).join(' ');
    age = user['age'] as int?;
    avatar = user['avatar'] as Uint8List?;
  }

  void _clearUser() {
    _userId = null;
    _username = null;
    _name = null;
    _email = null;
    firstName = lastName = '';
    age = null;
    avatar = null;
  }

  void clearError() {
    _errorMessage = null;
    notifyListeners();
  }
}
