// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Whether the app can be in another language than English. Off for now: the
/// translations are there, but the app neither offers them nor follows the
/// phone's language.
const languageChoiceEnabled = false;

/// The languages the app is translated to. Each but English has a file in
/// `assets/i18n`.
enum AppLanguage {
  english('English', Locale('en')),
  serbian('Srpski', Locale.fromSubtags(languageCode: 'sr', scriptCode: 'Latn'));

  const AppLanguage(this.ownName, this.locale);

  /// What its speakers call it.
  final String ownName;
  final Locale locale;
}

/// The language the user picked, or null to follow the phone.
class LanguageSetting extends ValueNotifier<AppLanguage?> {
  /// Starts with [value] and forgets changes when the app closes.
  LanguageSetting([super.value]) : _preferences = null;

  LanguageSetting._saved(super.value, this._preferences);

  static const _key = 'language';

  final SharedPreferencesAsync? _preferences;

  /// The setting from the last time, kept up to date with every change.
  static Future<LanguageSetting> load() async {
    final preferences = SharedPreferencesAsync();
    final saved = await preferences.getString(_key);
    return LanguageSetting._saved(
      AppLanguage.values.asNameMap()[saved],
      preferences,
    );
  }

  Future<void> choose(AppLanguage? language) async {
    value = language;
    if (language == null) {
      await _preferences?.remove(_key);
    } else {
      await _preferences?.setString(_key, language.name);
    }
  }
}
