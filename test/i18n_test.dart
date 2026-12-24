// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:io';

import 'package:flutter_gettext/flutter_gettext.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shokac/src/state/language.dart';

void main() {
  final template = File('assets/i18n/shokac.pot').readAsStringSync();

  GettextLocalizations load(AppLanguage language, List<String> missing) =>
      GettextLocalizations.fromPO(
        File('assets/i18n/${language.locale.languageCode}.po')
            .readAsStringSync(),
        onWarning: missing.add,
      );

  for (final language in AppLanguage.values) {
    if (language == AppLanguage.english) continue;
    test('${language.name} has every message', () {
      final missing = <String>[];
      final texts = load(language, missing);
      final messages = [
        for (final entry in template.trim().split('\n\n').skip(1))
          if (!entry.contains('msgid_plural')) _msgid(entry),
      ];
      expect(messages, hasLength(greaterThan(90)));
      messages.forEach(texts.translate);
      expect(missing, isEmpty);
    });
  }

  test('Serbian has three plural forms', () {
    final missing = <String>[];
    final texts = load(AppLanguage.serbian, missing);
    String devices(int count) => texts.translate(
      '{count} device connected',
      keyPlural: '{count} devices connected',
      nArgs: {'count': count},
    );
    expect(devices(1), '1 povezan uređaj');
    expect(devices(2), '2 povezana uređaja');
    expect(devices(5), '5 povezanih uređaja');
    expect(devices(21), '21 povezan uređaj');
    expect(missing, isEmpty);
  });
}

/// The message of a template entry, joined from its lines.
String _msgid(String entry) => entry
    .split('\n')
    .where((line) => !line.startsWith('#') && !line.startsWith('msgstr'))
    .map((line) => line.substring(line.indexOf('"') + 1, line.length - 1))
    .join()
    .replaceAll(r'\n', '\n');
