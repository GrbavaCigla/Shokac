// SPDX-License-Identifier: GPL-3.0-or-later
import '../protocol/command.dart';

/// Equalizer presets and their codes on the wire.
enum Preset {
  standard(0x01, 'Standard', 'Balanced, for everyday listening.'),
  vocal(0x02, 'Vocal', 'Clearer speech for podcasts and audiobooks.'),
  bassBoost(0x03, 'Bass boost', 'More low end.'),
  trebleBoost(0x04, 'Treble boost', 'Brighter highs.'),
  classic(
    0x08,
    'Classic',
    'Bone conduction only, with the air-conduction speaker off.',
  ),
  volumeBoost(0x0a, 'Volume boost', 'Louder, for noisy places.'),
  swimming(0x07, 'Swimming', 'For use under water. Works in MP3 mode only.'),
  privacy(0x09, 'Privacy', 'Leaks less sound to people nearby.'),
  custom(0x05, 'Custom', 'Your own mix.');

  const Preset(this.code, this.label, this.description);

  final int code;
  final String label;
  final String description;

  /// Null for a code we don't know. The OpenRun Pro 2 also reports 0 until its
  /// equalizer has been set for the first time.
  static Preset? fromCode(int code) {
    for (final preset in values) {
      if (preset.code == code) return preset;
    }
    return null;
  }
}

/// Settings that are read and written as one number.
enum Setting {
  language(Command.languageGet, Command.languageSet),
  noiseCancelling(Command.noiseCancellingGet, Command.noiseCancellingSet),
  noiseCancellingLevel(
    Command.noiseCancellingLevelGet,
    Command.noiseCancellingLevelSet,
  ),
  dolbyAtmos(Command.dolbyAtmosGet, Command.dolbyAtmosSet),
  headTracking(Command.headTrackingGet, Command.headTrackingSet),
  wearingDetection(Command.wearingDetectionGet, Command.wearingDetectionSet),
  mediaSource(Command.mediaSourceGet, Command.mediaSourceSet),
  mp3PlaybackMode(Command.mp3PlaybackModeGet, Command.mp3PlaybackModeSet),
  controls(Command.controlsGet, Command.controlsSet);

  const Setting(this.get, this.set);

  final Command get;
  final Command set;
}

const minGain = -5;
const maxGain = 5;

/// What one Shokz model can do, and how its messages differ.
class HeadsetModel {
  const HeadsetModel({
    required this.name,
    required this.presets,
    this.settings = const {Setting.language},
    this.presetTuning = const {},
    this.customBands = 5,
    this.equalizerV2 = false,
    this.earbuds = false,
    this.known = true,
  });

  final String name;
  final List<Preset> presets;
  final Set<Setting> settings;

  /// The seven bytes the official app sends after the preset code. They differ
  /// between models. Presets that are not listed get zeros.
  final Map<Preset, List<int>> presetTuning;

  final int customBands;

  /// Reads the equalizer and writes the custom preset with the newer commands.
  final bool equalizerV2;

  /// Two earbuds in a charging case, each with its own battery.
  final bool earbuds;

  /// False when the headset's name was not recognized.
  final bool known;

  /// What to call a headset of this model: its Bluetooth name if the model is
  /// not one we know.
  String displayName(String bluetoothName) => known ? name : bluetoothName;

  List<int> presetArgs(Preset preset) {
    assert(preset != Preset.custom, 'custom needs band gains');
    return [preset.code, ...presetTuning[preset] ?? List.filled(7, 0)];
  }

  /// Arguments for a custom equalizer, bands from low to high frequency.
  List<int> customArgs(List<int> bands) {
    if (bands.length != customBands) {
      throw ArgumentError('$name takes $customBands bands');
    }
    if (bands.any((gain) => gain < minGain || gain > maxGain)) {
      throw ArgumentError('gains must be from $minGain to $maxGain');
    }
    final raw = [for (final gain in bands) gain & 0xff];
    return equalizerV2
        ? [Preset.custom.code, bands.length, ...raw]
        : [Preset.custom.code, ...raw, 0, 0];
  }

  static HeadsetModel forName(String name) => switch (name) {
    'OpenRun Pro 2 by Shokz' => openRunPro2,
    'OpenSwim Pro by Shokz' => openSwimPro,
    'OpenFit Pro by Shokz' => openFitPro,
    _ => unknown,
  };

  static const openRunPro2 = HeadsetModel(
    name: 'OpenRun Pro 2',
    presets: [
      Preset.standard,
      Preset.classic,
      Preset.volumeBoost,
      Preset.vocal,
      Preset.bassBoost,
      Preset.trebleBoost,
      Preset.custom,
    ],
    presetTuning: {
      Preset.vocal: [0xfa, 0xfe, 0x04, 0x05, 0x01, 0x00, 0x00],
      Preset.bassBoost: [0x09, 0xf9, 0x00, 0x00, 0x00, 0x00, 0x00],
      Preset.trebleBoost: [0x00, 0x00, 0x01, 0x04, 0x05, 0x00, 0x00],
    },
  );

  static const openSwimPro = HeadsetModel(
    name: 'OpenSwim Pro',
    presets: [Preset.standard, Preset.vocal, Preset.swimming],
    settings: {
      Setting.mediaSource,
      Setting.mp3PlaybackMode,
      Setting.controls,
      Setting.language,
    },
    presetTuning: {Preset.vocal: _vocal},
  );

  static const openFitPro = HeadsetModel(
    name: 'OpenFit Pro',
    presets: [
      Preset.standard,
      Preset.vocal,
      Preset.bassBoost,
      Preset.trebleBoost,
      Preset.privacy,
      Preset.custom,
    ],
    settings: {
      Setting.noiseCancelling,
      Setting.noiseCancellingLevel,
      Setting.dolbyAtmos,
      Setting.headTracking,
      Setting.wearingDetection,
      Setting.language,
    },
    presetTuning: {
      Preset.vocal: _vocal,
      Preset.bassBoost: [0x02, 0x01, 0xfe, 0xff, 0x00, 0x00, 0x00],
      Preset.trebleBoost: [0x00, 0x00, 0x01, 0x04, 0x05, 0x00, 0x00],
    },
    customBands: 10,
    equalizerV2: true,
    earbuds: true,
  );

  /// Any other Shokz. It ignores what it doesn't support.
  static const unknown = HeadsetModel(
    name: 'Shokz headset',
    presets: Preset.values,
    presetTuning: {Preset.vocal: _vocal},
    known: false,
  );

  static const _vocal = [0xfc, 0x00, 0x03, 0x02, 0x02, 0x00, 0x00];
}
