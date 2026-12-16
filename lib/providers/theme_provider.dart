import 'package:flutter/material.dart';

import '../services/storage_service.dart';

class ThemeProvider extends ChangeNotifier {
  ThemeProvider({required this._storage, ThemeMode initial = ThemeMode.system})
    : _mode = initial;

  static const _key = 'theme_mode';
  final StorageService _storage;
  ThemeMode _mode;
  ThemeMode get mode => _mode;

  static Future<ThemeMode> loadMode(StorageService storage) async {
    try {
      final saved = await storage.loadString(_key);
      return ThemeMode.values.firstWhere(
        (mode) => mode.name == saved,
        orElse: () => ThemeMode.system,
      );
    } catch (error) {
      debugPrint('Lecture du thème impossible : $error');
      return ThemeMode.system;
    }
  }

  Future<bool> _pending = Future.value(true);

  /// Applique immédiatement le choix. Le résultat indique si la sauvegarde a réussi.
  Future<bool> setMode(ThemeMode mode) {
    if (_mode == mode) return _pending;
    _mode = mode;
    // Les écritures restent ordonnées même si le stockage est lent.
    final result = _pending = _pending.then((_) => _save(mode));
    notifyListeners();
    return result;
  }

  Future<bool> _save(ThemeMode mode) async {
    try {
      await _storage.saveString(_key, mode.name);
      return true;
    } catch (error) {
      debugPrint('Sauvegarde du thème impossible : $error');
      return false;
    }
  }
}
