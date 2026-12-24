// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:flutter/widgets.dart';
import 'package:una/una.dart';

import '../bluetooth/bluetooth.dart';
import '../state/band_store.dart';
import 'home_page.dart';
import 'theme.dart';

class ShokacApp extends StatelessWidget {
  const ShokacApp({required this.bluetooth, required this.store, super.key});

  final Bluetooth bluetooth;
  final BandStore store;

  @override
  Widget build(BuildContext context) => UnaApp(
    title: 'Šokac',
    theme: lightTheme,
    darkTheme: darkTheme,
    themeMode: UnaThemeMode.system,
    home: HomePage(bluetooth: bluetooth, store: store),
  );
}
