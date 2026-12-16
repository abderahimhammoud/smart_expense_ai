import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smart_expense_ai/providers/theme_provider.dart';
import 'package:smart_expense_ai/services/storage_service.dart';

class ControlledStorage extends StorageService {
  final writes = <String>[];
  bool failRead = false;
  bool failSave = false;
  Completer<void>? firstWrite;

  @override
  Future<String?> loadString(String key) async {
    if (failRead) throw StateError('lecture');
    return super.loadString(key);
  }

  @override
  Future<void> saveString(String key, String value) async {
    writes.add(value);
    if (failSave) throw StateError('écriture');
    if (writes.length == 1) await firstWrite?.future;
    await super.saveString(key, value);
  }
}

void main() {
  late ControlledStorage storage;
  late ThemeProvider provider;
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    storage = ControlledStorage();
    provider = ThemeProvider(storage: storage);
  });
  tearDown(() => provider.dispose());

  test('Sans préférence, le mode système est actif', () async {
    expect(provider.mode, ThemeMode.system);
    expect(await ThemeProvider.loadMode(storage), ThemeMode.system);
    expect(storage.writes, isEmpty);
  });

  for (final (mode, value) in [
    (ThemeMode.light, 'light'),
    (ThemeMode.dark, 'dark'),
    (ThemeMode.system, 'system'),
  ]) {
    test('Sélection immédiate de $value et notification unique', () async {
      if (mode == ThemeMode.system) await provider.setMode(ThemeMode.light);
      final changes = <ThemeMode>[];
      provider.addListener(() => changes.add(provider.mode));
      final result = provider.setMode(mode);
      expect(provider.mode, mode);
      expect(changes, [mode]);
      expect(await result, isTrue);
      expect(changes, [mode]);
    });

    test('Sauvegarde de $value via StorageService', () async {
      if (mode == ThemeMode.system) await provider.setMode(ThemeMode.dark);
      await provider.setMode(mode);
      expect(await StorageService().loadString('theme_mode'), value);
    });

    test('Restauration de $value sans réécriture', () async {
      SharedPreferences.setMockInitialValues({'theme_mode': value});
      final restored = ThemeProvider(
        storage: storage,
        initial: await ThemeProvider.loadMode(storage),
      );
      addTearDown(restored.dispose);
      expect(restored.mode, mode);
      expect(storage.writes, isEmpty);
    });
  }

  test('Aucun doublon pendant ou après une sauvegarde', () async {
    int count = 0;
    provider.addListener(() => count++);
    final pending = provider.setMode(ThemeMode.dark);
    await provider.setMode(ThemeMode.dark);
    await pending;
    await provider.setMode(ThemeMode.dark);
    expect(count, 1);
    expect(storage.writes, ['dark']);
  });

  test('Valeur invalide', () async {
    SharedPreferences.setMockInitialValues({'theme_mode': 'inconnu'});
    expect(await ThemeProvider.loadMode(storage), ThemeMode.system);
  });

  test('Erreur de lecture', () async {
    storage.failRead = true;
    expect(await ThemeProvider.loadMode(storage), ThemeMode.system);
  });

  test(
    'Une erreur de sauvegarde garde le choix actif et permet le suivant',
    () async {
      storage.failSave = true;
      expect(await provider.setMode(ThemeMode.dark), isFalse);
      expect(provider.mode, ThemeMode.dark);
      storage.failSave = false;
      expect(await provider.setMode(ThemeMode.light), isTrue);
      expect(await ThemeProvider.loadMode(storage), ThemeMode.light);
    },
  );

  test('Une écriture lente ne peut pas écraser le dernier choix', () async {
    storage.firstWrite = Completer<void>();
    final changes = [
      provider.setMode(ThemeMode.dark),
      provider.setMode(ThemeMode.system),
      provider.setMode(ThemeMode.light),
    ];
    await Future<void>.delayed(Duration.zero);
    expect(storage.writes, ['dark']);
    expect(provider.mode, ThemeMode.light);
    storage.firstWrite!.complete();
    expect(await Future.wait(changes), everyElement(isTrue));
    expect(await ThemeProvider.loadMode(storage), ThemeMode.light);
  });

  test('Les autres préférences restent intactes', () async {
    for (final key in ['expenses_v1', 'budgets_v1', 'rules_v1']) {
      await storage.saveString(key, '[]');
    }
    await provider.setMode(ThemeMode.dark);
    for (final key in ['expenses_v1', 'budgets_v1', 'rules_v1']) {
      expect(await storage.loadString(key), '[]');
    }
  });
}
