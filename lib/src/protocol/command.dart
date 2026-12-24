// SPDX-License-Identifier: GPL-3.0-or-later

/// Set in the code of every reply: a reply's code is the request's code with
/// this bit added.
const responseMask = 0x8000;

/// The commands the app uses, each a group and a code.
///
/// Group 1 sets something, group 2 reads something, and group 3 is a message
/// the headset sends on its own.
enum Command {
  firmwareGet(0x02, 0x0002),
  batteryGet(0x02, 0x0003),
  rememberedDevicesGet(0x02, 0x0004),
  playbackGet(0x02, 0x0005),
  languageGet(0x02, 0x0006),
  volumeGet(0x02, 0x0007),
  equalizerGet(0x02, 0x0008),
  caseBatteryGet(0x02, 0x000b),
  multipointGet(0x02, 0x0010),
  controlsGet(0x02, 0x001b),
  mediaSourceGet(0x02, 0x001c),
  mp3PlaybackModeGet(0x02, 0x001d),
  wearingDetectionGet(0x02, 0x0022),
  dolbyAtmosGet(0x02, 0x002b),
  headTrackingGet(0x02, 0x003c),
  noiseCancellingLevelGet(0x02, 0x003d),
  noiseCancellingGet(0x02, 0x003e),
  equalizerV2Get(0x02, 0x0043),

  languageSet(0x01, 0x0002),
  deviceConnect(0x01, 0x000b),
  deviceDisconnect(0x01, 0x000c),
  equalizerSet(0x01, 0x000e),
  multipointOff(0x01, 0x0010),
  multipointOn(0x01, 0x0011),
  wearingDetectionSet(0x01, 0x001f),
  controlsSet(0x01, 0x0024),
  mediaSourceSet(0x01, 0x0025),
  mp3PlaybackModeSet(0x01, 0x0026),
  dolbyAtmosSet(0x01, 0x002b),
  headTrackingSet(0x01, 0x003c),
  noiseCancellingSet(0x01, 0x003e),
  noiseCancellingLevelSet(0x01, 0x003f),
  equalizerCustomSet(0x01, 0x0063),

  volumeNotify(0x03, 0x0005),
  playbackNotify(0x03, 0x0006),
  equalizerNotify(0x03, 0x0009),
  devicesNotify(0x03, 0x000b),
  mediaSourceNotify(0x03, 0x000c);

  const Command(this.group, this.code);

  final int group;
  final int code;

  int get replyCode => code | responseMask;

  /// The command with this group and code, or null if it is not known.
  static Command? lookup(int group, int code) {
    for (final command in values) {
      if (command.group == group && command.code == code) return command;
    }
    return null;
  }
}
