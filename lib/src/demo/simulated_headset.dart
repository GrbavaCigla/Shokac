// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:async';
import 'dart:typed_data';

import '../headset/link.dart';
import '../headset/model.dart';
import '../protocol/command.dart';
import '../protocol/frame.dart';

/// A pretend headset, for the tests and for running the app without one.
///
/// It answers the way a real OpenRun Pro 2 does: long replies are split over
/// several frames, and commands it doesn't support get no answer.
class SimulatedHeadset implements HeadsetLink {
  SimulatedHeadset({
    this.model = HeadsetModel.openRunPro2,
    this.delay = Duration.zero,
  });

  final HeadsetModel model;
  final Duration delay;

  int batteryLevel = 7;
  int volume = 13;
  bool playing = true;
  int preset = Preset.standard.code;
  List<int> bands = [];
  bool multipoint = true;
  bool full = false;
  final settings = <Setting, int>{};
  final devices = <SimulatedDevice>[];

  /// Replies to send in place of the usual ones. The commands still work.
  final oddReplies = <Command, List<int>>{};

  /// Commands whose first request goes unanswered.
  final ignoreOnce = <Command>{};

  /// Everything received, in order.
  final received = <Message>[];

  final _decoder = FrameDecoder();
  final _output = StreamController<Uint8List>();

  @override
  Stream<Uint8List> get input => _output.stream;

  @override
  Future<void> send(Uint8List data) async {
    if (_output.isClosed) throw StateError('closed');
    for (final message in _decoder.feed(data)) {
      received.add(message);
      if (delay > Duration.zero) await Future<void>.delayed(delay);
      _handle(message);
    }
  }

  @override
  Future<void> close() async {
    // Not awaited: it only completes once the listener has seen the end.
    unawaited(_output.close());
  }

  void notify(Command command, [List<int> args = const []]) =>
      _send(command.group, command.code, args);

  void _send(int group, int code, List<int> args) {
    if (_output.isClosed) return;
    encodeReplyFrames(encodePayload(group, code, args)).forEach(_output.add);
  }

  void _handle(Message message) {
    final command = message.command;
    if (command == null || ignoreOnce.remove(command)) return;
    final reply = _answer(command, message.args);
    if (reply == null) return;
    _send(command.group, command.replyCode, oddReplies[command] ?? reply);
  }

  List<int>? _answer(Command command, Uint8List args) {
    const ok = [0, 0, 0, 0];
    for (final setting in model.settings) {
      if (command == setting.get) return [0, settings[setting] ?? 0];
      if (command == setting.set) {
        settings[setting] = args[0];
        return setting == Setting.language ? [0, args[0], 0, 0] : ok;
      }
    }
    switch (command) {
      case Command.firmwareGet:
        const version = 'BOS_HU_R_47_20251023';
        return [
          0,
          ...version.codeUnits,
          ...List.filled(34 - version.length, 0),
        ];
      case Command.batteryGet:
        return model.earbuds
            ? [0, batteryLevel, batteryLevel]
            : [0, batteryLevel, 0xff, 0];
      case Command.caseBatteryGet when model.earbuds:
        return [0, 55];
      case Command.volumeGet:
        return [0, volume, 0, 0];
      case Command.playbackGet:
        return [0, playing ? 0xff : 0, 0, 0];
      case Command.equalizerGet when !model.equalizerV2:
        final custom = preset == Preset.custom.code;
        return [0, preset, ...custom ? bands : List.filled(5, 0), 0];
      case Command.equalizerV2Get when model.equalizerV2:
        return [0, preset, bands.length, ...bands];
      case Command.equalizerSet:
        preset = args[0];
        if (preset == Preset.custom.code) bands = args.sublist(1, 6);
        return ok;
      case Command.equalizerCustomSet when model.equalizerV2:
        preset = args[0];
        bands = args.sublist(2, 2 + args[1]);
        return ok;
      case Command.multipointGet:
        return [0, multipoint ? 1 : 0, 1, 0];
      case Command.multipointOn:
        multipoint = true;
        return ok;
      case Command.multipointOff:
        multipoint = false;
        for (final device in devices) {
          device.connected = _same(device.wireAddress, args);
        }
        return ok;
      case Command.rememberedDevicesGet:
        return [
          0,
          devices.length,
          for (final (index, device) in devices.indexed) ...[
            index,
            ...device.wireAddress,
            device.connected ? 1 : 0,
            31,
            ...device.name.codeUnits,
            ...List.filled(31 - device.name.length, 0),
          ],
        ];
      case Command.deviceConnect when full:
        return [0, 4, 0, 0];
      case Command.deviceConnect || Command.deviceDisconnect:
        for (final device in devices) {
          if (_same(device.wireAddress, args)) {
            device.connected = command == Command.deviceConnect;
          }
        }
        return ok;
      default:
        return null;
    }
  }

  static bool _same(List<int> a, List<int> b) => a.join(',') == b.join(',');
}

class SimulatedDevice {
  SimulatedDevice(this.name, this.wireAddress, {this.connected = false});

  final String name;

  /// Least significant byte first, as on the wire.
  final List<int> wireAddress;
  bool connected;
}
