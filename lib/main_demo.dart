// SPDX-License-Identifier: GPL-3.0-or-later

/// The app with a simulated headset, for trying it without a real one:
///
///     flutter run -t lib/main_demo.dart
library;

import 'package:flutter/widgets.dart';

import 'src/demo/demo_bluetooth.dart';
import 'src/state/band_store.dart';
import 'src/state/language.dart';
import 'src/ui/app.dart';

void main() => runApp(
  ShokacApp(
    bluetooth: DemoBluetooth(),
    store: MemoryBandStore(),
    language: languageChoiceEnabled ? LanguageSetting() : null,
  ),
);
