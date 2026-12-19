import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'translations.dart';

class AppLanguage extends ChangeNotifier {
  static const delegates = [
    LanguageDelegate(),
    ...GlobalMaterialLocalizations.delegates,
  ];
  static const names = {'fr': 'Français', 'en': 'English', 'ar': 'العربية'};
  static const locales = [Locale('fr'), Locale('en'), Locale('ar')];
  static const _key = 'app.language';
  String _code = 'fr';
  Locale get locale => Locale(_code);

  Future<void> load() async {
    try {
      final value = (await SharedPreferences.getInstance()).getString(_key);
      if (value != null && names.containsKey(value)) _code = value;
    } catch (_) {
      // Keep French when device preferences are unavailable.
    }
  }

  Future<bool> select(String code) async {
    if (!names.containsKey(code)) return false;
    _code = code;
    notifyListeners();
    try {
      return await (await SharedPreferences.getInstance()).setString(
        _key,
        code,
      );
    } catch (_) {
      return false;
    }
  }
}

class LanguageDelegate extends LocalizationsDelegate<AppLocale> {
  const LanguageDelegate();
  @override
  bool isSupported(Locale locale) =>
      AppLanguage.names.containsKey(locale.languageCode);
  @override
  Future<AppLocale> load(Locale locale) =>
      SynchronousFuture(AppLocale(locale.languageCode));
  @override
  bool shouldReload(LanguageDelegate old) => false;
}

class AppLocale {
  const AppLocale(this.code);
  final String code;
}

extension AppStrings on BuildContext {
  String? validation(String? value) => value == null ? null : tr(value);
  String month(String label) => label.split(' ').map(tr).join(' ');
  String tr(String french) {
    final entry = translations[french];
    if (entry == null) return french;
    return switch (Localizations.of<AppLocale>(this, AppLocale)?.code) {
      'en' => entry.$1,
      'ar' => entry.$2,
      _ => french,
    };
  }
}
