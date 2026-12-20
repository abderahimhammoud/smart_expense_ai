import 'package:shared_preferences/shared_preferences.dart';

import '../services/storage_service.dart';
import '../repositories/user_repository.dart';

class SessionService {
  static const String _sessionKey = 'current_user_id';

  final StorageService _storage;
  final UserRepository _userRepository;

  SessionService({StorageService? storage, UserRepository? userRepository})
    : _storage = storage ?? StorageService(),
      _userRepository = userRepository ?? UserRepository();

  Future<void> saveSession(String userId) async {
    await _storage.saveString(_sessionKey, userId);
  }

  Future<String?> getCurrentUserId() async {
    final userId = await _storage.loadString(_sessionKey);

    if (userId == null || userId.isEmpty) {
      return null;
    }

    final user = await _userRepository.findById(userId);

    if (user == null) {
      await clearSession();
      return null;
    }

    return userId;
  }

  Future<void> clearSession() async {
    final prefs = await SharedPreferences.getInstance();
    if (!await prefs.remove(_sessionKey)) {
      throw StateError('Impossible de supprimer la session.');
    }
  }
}
