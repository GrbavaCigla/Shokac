// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:flutter/widgets.dart';

import '../bluetooth/bluetooth.dart';
import '../headset/client.dart';
import '../headset/model.dart';
import 'translate.dart';

String presetName(BuildContext context, Preset preset) => switch (preset) {
  Preset.standard => context.tr('Standard'),
  Preset.vocal => context.tr('Vocal'),
  Preset.bassBoost => context.tr('Bass boost'),
  Preset.trebleBoost => context.tr('Treble boost'),
  Preset.classic => context.tr('Classic'),
  Preset.volumeBoost => context.tr('Volume boost'),
  Preset.swimming => context.tr('Swimming'),
  Preset.privacy => context.tr('Privacy'),
  Preset.custom => context.tr('Custom'),
};

String presetDescription(BuildContext context, Preset preset) =>
    switch (preset) {
      Preset.standard => context.tr('Balanced, for everyday listening.'),
      Preset.vocal => context.tr('Clearer speech for podcasts and audiobooks.'),
      Preset.bassBoost => context.tr('More low end.'),
      Preset.trebleBoost => context.tr('Brighter highs.'),
      Preset.classic => context.tr(
        'Bone conduction only, with the air-conduction speaker off.',
      ),
      Preset.volumeBoost => context.tr('Louder, for noisy places.'),
      Preset.swimming => context.tr(
        'For use under water. Works in MP3 mode only.',
      ),
      Preset.privacy => context.tr('Leaks less sound to people nearby.'),
      Preset.custom => context.tr('Your own mix.'),
    };

String errorMessage(BuildContext context, Object? error) => switch (error) {
  UnreachableException() => context.tr(
    'Could not reach the headset. Check that it is on and nearby.',
  ),
  ConnectionClosedException() => context.tr(
    'The connection to the headset was lost.',
  ),
  NoReplyException() => context.tr('The headset did not answer.'),
  TooManyDevicesException() => context.tr(
    'Too many devices are connected. Disconnect one first.',
  ),
  UnexpectedReplyException() => context.tr(
    'The headset sent an unexpected answer.',
  ),
  RefusedException() => context.tr('The headset refused the change.'),
  _ => '$error',
};
