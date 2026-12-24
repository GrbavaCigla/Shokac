// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:flutter/widgets.dart';
import 'package:flutter_gettext/flutter_gettext.dart';

/// Finds the text for the current language in `assets/i18n/<language>.po`. The
/// English text is the key, and what shows where a translation is missing.
///
/// `tool/i18n.sh` collects the messages from the code, so they have to be
/// written out in the call, with `{name}` for the parts that vary.
extension Translate on BuildContext {
  String tr(String message, [Map<String, Object>? args]) =>
      translate(message, nArgs: args);

  /// A message that depends on a number, which goes in as `{count}`.
  String trn(String one, String many, int count) =>
      translate(one, keyPlural: many, nArgs: {'count': count});
}
