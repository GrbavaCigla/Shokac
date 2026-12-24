// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:flutter/widgets.dart';

import 'src/bluetooth/classic_bluetooth.dart';
import 'src/state/band_store.dart';
import 'src/state/language.dart';
import 'src/ui/app.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(
    ShokacApp(
      bluetooth: ClassicBluetooth(),
      store: PreferencesBandStore(),
      language: languageChoiceEnabled ? await LanguageSetting.load() : null,
    ),
  );
}
