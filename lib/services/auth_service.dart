
import 'dart:convert';
import 'dart:math';

import 'package:cryptography/cryptography.dart';

import '../repositories/user_repository.dart';

class AuthService {
  final UserRepository _userRepository;

  AuthService({UserRepository? userRepository})
      : _userRepository = userRepository ?? UserRepository();

  static const int _iterations = 210000;
  static const int _keyLength = 256;

  final Pbkdf2 _algorithm = Pbkdf2(
    macAlgorithm: Hmac.sha256(),
    iterations: _iterations,
    bits: _keyLength,
  );

  List<int> _randomBytes(int length) {
    final random = Random.secure();
    return List<int>.generate(length, (_) => random.nextInt(256));
  }

  String _generateId() {
    return _randomBytes(16)
        .map((byte) => byte.toRadixString(16).padLeft(2, '0'))
        .join();
  }

  String _normalizeEmail(String email) {
    return email.trim().toLowerCase();
  }

  bool _isValidEmail(String email) {
    final pattern = RegExp(
      r'^[a-zA-Z0-9.!#$%&*+/=?^_`{|}~-]+@[a-zA-Z0-9](?:[a-zA-Z0-9-]*[a-zA-Z0-9])?(?:\.[a-zA-Z0-9](?:[a-zA-Z0-9-]*[a-zA-Z0-9])?)+$',
    );

    return pattern.hasMatch(email);
  }

  Future<String> _hashPassword(
    String password,
    List<int> salt,
  ) async {
    final secretKey = await _algorithm.deriveKey(
      secretKey: SecretKey(utf8.encode(password)),
      nonce: salt,
    );

    final bytes = await secretKey.extractBytes();

    return base64Encode(bytes);
  }

  bool _constantTimeEquals(String first, String second) {
    if (first.length != second.length) return false;

    var difference = 0;

    for (var i = 0; i < first.length; i++) {
      difference |= first.codeUnitAt(i) ^ second.codeUnitAt(i);
    }

    return difference == 0;
  }

  // Créer un nouveau compte.
  Future<String> register({
    required String username,
    required String name,
    required String email,
    required String password,
  }) async {
    final cleanUsername = username.trim();
    final cleanName = name.trim();
    final cleanEmail = _normalizeEmail(email);

    if (cleanUsername.length < 3) {
      throw ArgumentError(
        'Username doit contenir au moins 3 caractères.',
      );
    }

    if (cleanName.isEmpty) {
      throw ArgumentError('Le nom est obligatoire.');
    }

    if (!_isValidEmail(cleanEmail)) {
      throw ArgumentError('Veuillez saisir une adresse email valide.');
    }

    if (password.length < 8) {
      throw ArgumentError(
        'Password doit contenir au moins 8 caractères.',
      );
    }

    if (await _userRepository.usernameExists(cleanUsername)) {
      throw StateError('Ce username existe déjà.');
    }

    if (await _userRepository.emailExists(cleanEmail)) {
      throw StateError('Cette adresse email est déjà utilisée.');
    }

    final salt = _randomBytes(16);
    final passwordHash = await _hashPassword(password, salt);

    final userId = _generateId();

    await _userRepository.createUser(
      id: userId,
      username: cleanUsername,
      name: cleanName,
      email: cleanEmail,
      passwordHash: passwordHash,
      passwordSalt: base64Encode(salt),
      createdAt: DateTime.now().toIso8601String(),
    );

    return userId;
  }

  // Connexion avec Email et Password.
  Future<String?> login({
    required String email,
    required String password,
  }) async {
    final cleanEmail = _normalizeEmail(email);

    if (!_isValidEmail(cleanEmail)) {
      return null;
    }

    final user = await _userRepository.findByEmail(cleanEmail);

    if (user == null) return null;

    final storedHash = user['password_hash'] as String;
    final storedSalt = user['password_salt'] as String;

    final salt = base64Decode(storedSalt);
    final calculatedHash = await _hashPassword(password, salt);

    if (!_constantTimeEquals(calculatedHash, storedHash)) {
      return null;
    }

    return user['id'] as String;
  }

  Future<void> logout() async {
    // La session est gérée par SessionService.
  }
}
