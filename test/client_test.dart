// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:flutter_test/flutter_test.dart';
import 'package:shokac/src/demo/simulated_headset.dart';
import 'package:shokac/src/headset/client.dart';
import 'package:shokac/src/headset/model.dart';
import 'package:shokac/src/protocol/command.dart';

HeadsetClient connect(SimulatedHeadset headset) => HeadsetClient(
  headset,
  headset.model,
  timeout: const Duration(milliseconds: 30),
);

Matcher throwsAn<T>() => throwsA(isA<T>());

void main() {
  late SimulatedHeadset headset;
  late HeadsetClient client;

  setUp(() {
    headset = SimulatedHeadset();
    client = connect(headset);
  });
  tearDown(() => client.close());

  test('reads firmware and battery', () async {
    expect(await client.firmware(), 'BOS_HU_R_47_20251023');
    expect(await client.battery(), [80]);
  });

  test('reads volume and playback', () async {
    expect(await client.volume(), 13);
    expect(await client.playing(), isTrue);
    headset.playing = false;
    expect(await client.playing(), isFalse);
  });

  test('every OpenRun Pro 2 preset sends the bytes from PROTOCOL.md', () async {
    const expected = {
      Preset.standard: [0x01, 0, 0, 0, 0, 0, 0, 0],
      Preset.vocal: [0x02, 0xfa, 0xfe, 0x04, 0x05, 0x01, 0, 0],
      Preset.bassBoost: [0x03, 0x09, 0xf9, 0, 0, 0, 0, 0],
      Preset.trebleBoost: [0x04, 0, 0, 0x01, 0x04, 0x05, 0, 0],
      Preset.classic: [0x08, 0, 0, 0, 0, 0, 0, 0],
      Preset.volumeBoost: [0x0a, 0, 0, 0, 0, 0, 0, 0],
    };
    for (final MapEntry(key: preset, value: args) in expected.entries) {
      await client.setPreset(preset);
      expect(headset.received.last.args, args);
      expect((await client.equalizer()).preset, preset);
    }
    expect({
      ...expected.keys,
      Preset.custom,
    }, HeadsetModel.openRunPro2.presets.toSet());
  });

  test('custom equalizer keeps negative gains', () async {
    await client.setCustomEqualizer([2, 1, 0, -1, -2]);
    expect(headset.received.last.args, [5, 2, 1, 0, 0xff, 0xfe, 0, 0]);
    expect((await client.equalizer()).bands, [2, 1, 0, -1, -2]);
  });

  test('rejects gains the headset does not have', () {
    expect(
      () => client.setCustomEqualizer([6, 0, 0, 0, 0]),
      throwsArgumentError,
    );
    expect(() => client.setCustomEqualizer([0, 0]), throwsArgumentError);
  });

  test('an equalizer that was never set has no preset', () async {
    headset.preset = 0;
    expect((await client.equalizer()).preset, isNull);
  });

  test('OpenFit Pro uses the newer equalizer commands', () async {
    final earbuds = SimulatedHeadset(model: HeadsetModel.openFitPro);
    final client = connect(earbuds);
    addTearDown(client.close);
    final bands = [5, 4, 3, 2, 1, 0, -1, -2, -3, -5];
    await client.setCustomEqualizer(bands);
    expect(earbuds.received.last.command, Command.equalizerCustomSet);
    expect((await client.equalizer()).bands, bands);
    expect(await client.battery(), [80, 80]);
    expect(await client.caseBattery(), 55);
  });

  test('a new language is answered with the language', () async {
    // 00 02 00 00, as seen on a real OpenRun Pro 2.
    await client.setSetting(Setting.language, 2);
    expect(headset.settings[Setting.language], 2);
  });

  test('settings are written as 32-bit numbers', () async {
    await client.setSetting(Setting.language, 2);
    expect(headset.received.last.args, [2, 0, 0, 0]);
    expect(await client.setting(Setting.language), 2);
  });

  group('multipoint', () {
    const address = '11:22:33:44:55:66';

    setUp(() {
      for (var i = 0; i < 5; i++) {
        headset.devices.add(
          SimulatedDevice('Phone $i', [
            0x66 + i,
            0x55,
            0x44,
            0x33,
            0x22,
            0x11,
          ], connected: i < 2),
        );
      }
    });

    test('reads a device list split over several frames', () async {
      final devices = await client.rememberedDevices();
      expect(devices.map((d) => d.name), [
        for (var i = 0; i < 5; i++) 'Phone $i',
      ]);
      expect(devices.first.address, address);
      expect(devices.where((d) => d.connected), hasLength(2));
    });

    test('turning it off names the device to keep, reversed', () async {
      await client.multipointOff(keep: address);
      expect(headset.received.last.args, [0x66, 0x55, 0x44, 0x33, 0x22, 0x11]);
      expect(await client.multipoint(), isFalse);
      final connected = (await client.rememberedDevices()).where(
        (d) => d.connected,
      );
      expect(connected.single.address, address);
    });

    test('says so when too many devices are connected', () {
      headset.full = true;
      expect(client.connectDevice(address), throwsAn<RefusedException>());
    });
  });

  test('asks again when a request goes unanswered', () async {
    headset.ignoreOnce.add(Command.batteryGet);
    expect(await client.battery(), [80]);
    expect(headset.received, hasLength(2));
  });

  test('gives up on a command the headset does not support', () async {
    await expectLater(
      client.setting(Setting.controls),
      throwsAn<NoReplyException>(),
    );
    expect(headset.received, hasLength(3));
    expect(await client.battery(), [80], reason: 'still usable afterwards');
  });

  test('sends one request at a time', () async {
    headset.ignoreOnce.add(Command.firmwareGet);
    final results = await Future.wait([client.firmware(), client.battery()]);
    expect(results, hasLength(2));
    expect(headset.received.map((m) => m.command), [
      Command.firmwareGet,
      Command.firmwareGet,
      Command.batteryGet,
    ]);
  });

  test('notifications do not get mistaken for replies', () async {
    final notified = client.notifications.first;
    final battery = client.battery();
    headset.notify(Command.equalizerNotify, [8]);
    expect(await battery, [80]);
    expect((await notified).command, Command.equalizerNotify);
  });

  test('a lost connection fails the request in progress', () async {
    headset.ignoreOnce.add(Command.batteryGet);
    final battery = expectLater(
      client.battery(),
      throwsAn<ConnectionClosedException>(),
    );
    await pumpEventQueue();
    await headset.close();
    await battery;
    await client.closed;
    await expectLater(client.firmware(), throwsAn<ConnectionClosedException>());
  });

  test('model is recognized by Bluetooth name', () {
    expect(
      HeadsetModel.forName('OpenRun Pro 2 by Shokz'),
      HeadsetModel.openRunPro2,
    );
    expect(HeadsetModel.forName('OpenMove by Shokz').known, isFalse);
  });
}
