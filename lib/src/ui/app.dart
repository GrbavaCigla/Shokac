// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:flutter/widgets.dart';
import 'package:flutter_gettext/flutter_gettext.dart';
import 'package:una/una.dart';

import '../bluetooth/bluetooth.dart';
import '../state/band_store.dart';
import '../state/language.dart';
import 'home_page.dart';
import 'language_button.dart';
import 'theme.dart';

final _gettext = GettextLocalizationsDelegate();

class ShokacApp extends StatelessWidget {
  const ShokacApp({
    required this.bluetooth,
    required this.store,
    this.language,
    super.key,
  });

  final Bluetooth bluetooth;
  final BandStore store;

  /// Null to keep the app in English.
  final LanguageSetting? language;

  @override
  Widget build(BuildContext context) => LanguageScope(
    setting: language,
    child: ListenableBuilder(
      listenable: Listenable.merge([language]),
      builder: (context, _) => UnaApp(
        title: 'Šokac',
        locale: language == null
            ? AppLanguage.english.locale
            : language!.value?.locale,
        supportedLocales: [
          for (final language in AppLanguage.values) language.locale,
        ],
        localizationsDelegates: [_gettext],
        theme: lightTheme,
        darkTheme: darkTheme,
        themeMode: UnaThemeMode.system,
        home: HomePage(bluetooth: bluetooth, store: store),
      ),
    ),
  );
}
