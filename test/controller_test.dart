// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:flutter_test/flutter_test.dart';
import 'package:shokac/src/bluetooth/bluetooth.dart';
import 'package:shokac/src/demo/demo_bluetooth.dart';
import 'package:shokac/src/headset/client.dart';
import 'package:shokac/src/headset/model.dart';
import 'package:shokac/src/protocol/command.dart';
import 'package:shokac/src/state/band_store.dart';
import 'package:shokac/src/state/headset_controller.dart';

void main() {
  late DemoBluetooth bluetooth;
  late MemoryBandStore store;
  late HeadsetController controller;

  Future<HeadsetController> open({
    String name = 'OpenRun Pro 2 by Shokz',
  }) async {
    bluetooth = DemoBluetooth(names: [name], replyDelay: Duration.zero);
    controller = HeadsetController(
      headset: (await bluetooth.pairedHeadsets()).single,
      bluetooth: bluetooth,
      store: store,
      replyTimeout: const Duration(milliseconds: 30),
    );
    await controller.connect();
    return controller;
  }

  setUp(() => store = MemoryBandStore());
  tearDown(() => controller.dispose());

  test('reads everything after connecting', () async {
    await open();
    expect(controller.status, LinkStatus.connected);
    expect(controller.firmware, 'BOS_HU_R_47_20251023');
    expect(controller.battery, [80]);
    expect(controller.equalizer?.preset, Preset.standard);
    expect(controller.multipoint, isTrue);
    expect(controller.devices, hasLength(3));
    expect(controller.setting(Setting.language), 0);
    expect(controller.setting(Setting.noiseCancelling), isNull);
  });

  test('a preset change reaches the headset', () async {
    await open();
    await controller.setPreset(Preset.classic);
    expect(bluetooth.headset!.preset, Preset.classic.code);
    expect(controller.equalizer?.preset, Preset.classic);
  });

  test('custom bands come back after a switch and a new connection', () async {
    await open();
    await controller.setCustomBands([3, 1, 0, -1, -3]);
    await controller.setPreset(Preset.standard);
    controller.dispose();

    await open();
    expect(controller.customBands, [3, 1, 0, -1, -3]);
    await controller.setPreset(Preset.custom);
    expect((bluetooth.headset!.bands).map((b) => b.toSigned(8)), [
      3,
      1,
      0,
      -1,
      -3,
    ]);
  });

  test(
    'a preset picked elsewhere shows up when the headset reports it',
    () async {
      await open();
      bluetooth.headset!
        ..preset = Preset.vocal.code
        ..notify(Command.equalizerNotify, [Preset.vocal.code]);
      await pumpEventQueue();
      expect(controller.equalizer?.preset, Preset.vocal);
    },
  );

  test('turning multipoint off keeps this phone', () async {
    await open();
    expect(controller.thisPhone?.name, 'Demo phone');
    await controller.multipointOff(keep: controller.thisPhone!);
    expect(controller.multipoint, isFalse);
    expect(controller.devices.where((d) => d.connected).map((d) => d.name), [
      'Demo phone',
    ]);
  });

  test('a refused change is reported and the real state read back', () async {
    await open();
    bluetooth.headset!.full = true;
    final tablet = controller.devices.last;
    await expectLater(
      controller.connectDevice(tablet),
      throwsA(isA<RefusedException>()),
    );
    expect(controller.devices.last.connected, isFalse);
  });

  test('a change that took is no failure, whatever the reply', () async {
    await open();
    bluetooth.headset!.oddReplies[Command.languageSet] = [7, 0, 0, 0];
    await controller.setSetting(Setting.language, 2);
    expect(controller.setting(Setting.language), 2);
  });

  test('an unreachable headset can be tried again', () async {
    await open();
    controller.dispose();
    bluetooth.reachable = false;
    controller = HeadsetController(
      headset: (await bluetooth.pairedHeadsets()).single,
      bluetooth: bluetooth,
      store: store,
    );
    await controller.connect();
    expect(controller.status, LinkStatus.disconnected);
    expect(controller.error, isA<UnreachableException>());
    bluetooth.reachable = true;
    await controller.connect();
    expect(controller.status, LinkStatus.connected);
    expect(controller.error, isNull);
  });

  test('notices when the headset goes away', () async {
    await open();
    await bluetooth.headset!.close();
    await pumpEventQueue();
    expect(controller.status, LinkStatus.disconnected);
    await expectLater(
      controller.setPreset(Preset.vocal),
      throwsA(isA<ConnectionClosedException>()),
    );
  });

  test('turning Dolby Atmos off turns head tracking off', () async {
    await open(name: 'OpenFit Pro by Shokz');
    await controller.setSetting(Setting.dolbyAtmos, 1);
    await controller.setSetting(Setting.headTracking, 1);
    await controller.setSetting(Setting.dolbyAtmos, 0);
    expect(controller.setting(Setting.headTracking), 0);
    expect(controller.caseBattery, 55);
  });
}
