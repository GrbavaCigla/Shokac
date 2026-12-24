// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:flutter/widgets.dart';
import 'package:una/una.dart';

/// Colours of the OpenRun Pro 2 Eliud Kipchoge edition: a warm white body with
/// yellow running into orange along the edge.
abstract final class Swatch {
  static const yellow = Color(0xfffbc035);
  static const amber = Color(0xfff39b19);
  static const orange = Color(0xffed6c1c);
  static const redOrange = Color(0xffe8641a);

  /// Text on any of the above.
  static const ink = Color(0xff2a0e05);

  static const edge = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [yellow, amber, orange, redOrange],
    stops: [0, 0.35, 0.8, 1],
  );
}

// Built once: una compares themes and cross-fades when they differ.
final lightTheme = UnaThemeData(
  colorScheme: const EmberColorScheme.light(
    background: Color(0xfff3f2f1),
    primary: Swatch.orange,
    primaryForeground: Swatch.ink,
    ring: Swatch.orange,
    tint: Color(0xffae4205),
    accent: Color(0xffffe9c9),
    accentForeground: Color(0xff7a2e03),
    accentBorder: Swatch.amber,
    selection: Color(0x4df39b19),
  ),
);

final darkTheme = UnaThemeData(
  brightness: Brightness.dark,
  colorScheme: const EmberColorScheme.dark(
    background: Color(0xff0a0a0a),
    card: Color(0xff151515),
    popover: Color(0xff1c1c1c),
    bar: Color(0xff0a0a0a),
    primary: Swatch.orange,
    primaryForeground: Swatch.ink,
    ring: Swatch.amber,
    tint: Swatch.amber,
    tintForeground: Swatch.ink,
    accent: Color(0x52ed6c1c),
    accentForeground: Color(0xffffd58a),
    accentBorder: Swatch.orange,
    selection: Color(0x4df39b19),
  ),
);
