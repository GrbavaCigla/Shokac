// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import '../protocol/command.dart';
import '../protocol/frame.dart';
import 'link.dart';
import 'model.dart';

sealed class HeadsetException implements Exception {
  const HeadsetException(this.message);

  /// For developers. What the user sees is in `ui/messages.dart`.
  final String message;

  @override
  String toString() => message;
}

/// The headset did not answer. Headsets stay silent when they don't support a
/// command, so this often means just that.
class NoReplyException extends HeadsetException {
  NoReplyException(Command command)
    : super('The headset did not answer (${command.name}).');
}

/// The headset answered with an error.
class RefusedException extends HeadsetException {
  const RefusedException(super.message);
}

class TooManyDevicesException extends RefusedException {
  const TooManyDevicesException() : super('Too many devices are connected.');
}

/// The headset answered with something unreadable.
class UnexpectedReplyException extends HeadsetException {
  UnexpectedReplyException(Command command)
    : super('The headset sent an unexpected answer (${command.name}).');
}

class ConnectionClosedException extends HeadsetException {
  const ConnectionClosedException()
    : super('The connection to the headset was lost.');
}

class EqualizerState {
  const EqualizerState(this.preset, [this.bands]);

  /// Null when the equalizer was never set, or is on a preset we don't know.
  final Preset? preset;

  /// Band gains, low to high frequency. Only there for [Preset.custom].
  final List<int>? bands;
}

/// The highest volume seen on a headset, and probably the highest there is.
const maxVolume = 16;

/// A phone or computer the headset is paired with.
class RememberedDevice {
  const RememberedDevice({
    required this.address,
    required this.name,
    required this.connected,
  });

  final String address;
  final String name;
  final bool connected;
}

/// Bluetooth addresses travel least significant byte first.
List<int> _addressToWire(String address) => [
  for (final part in address.split(':').reversed) int.parse(part, radix: 16),
];

String _addressFromWire(List<int> raw) => raw.reversed
    .map((byte) => byte.toRadixString(16).padLeft(2, '0').toUpperCase())
    .join(':');

String _text(List<int> raw) {
  final end = raw.indexOf(0);
  return utf8.decode(end < 0 ? raw : raw.sublist(0, end), allowMalformed: true);
}

/// Sends commands to a headset and reads its replies.
class HeadsetClient {
  HeadsetClient(
    this._link,
    this.model, {
    this.timeout = const Duration(seconds: 2),
    this.attempts = 3,
  }) {
    _subscription = _link.input.listen(
      _onData,
      onError: (Object _) => _onClosed(),
      onDone: _onClosed,
    );
  }

  final HeadsetLink _link;
  final HeadsetModel model;
  final Duration timeout;
  final int attempts;

  final _decoder = FrameDecoder();
  final _notifications = StreamController<Message>.broadcast();
  final _closed = Completer<void>();
  late final StreamSubscription<Uint8List> _subscription;

  Future<void> _queue = Future.value();
  Command? _waitingFor;
  Completer<Message>? _reply;

  /// Messages the headset sends on its own.
  Stream<Message> get notifications => _notifications.stream;

  /// Completes when the connection ends.
  Future<void> get closed => _closed.future;

  void _onData(Uint8List data) {
    for (final message in _decoder.feed(data)) {
      final waitingFor = _waitingFor;
      if (waitingFor != null && message.answers(waitingFor)) {
        _waitingFor = null;
        _reply?.complete(message);
      } else if (!message.isReply) {
        _notifications.add(message);
      }
    }
  }

  void _onClosed() {
    if (_closed.isCompleted) return;
    _closed.complete();
    if (_waitingFor != null) {
      _waitingFor = null;
      _reply?.completeError(const ConnectionClosedException());
    }
    unawaited(_notifications.close());
  }

  Future<void> close() async {
    _onClosed();
    await _subscription.cancel();
    await _link.close();
  }

  /// Sends a command and waits for its reply, trying again if none comes.
  ///
  /// Requests go out one at a time: the headset does not answer reliably when
  /// they arrive in a burst.
  Future<Message> request(Command command, [List<int> args = const []]) {
    final result = _queue.then((_) => _request(command, args));
    _queue = result.then((_) {}, onError: (_) {});
    return result;
  }

  Future<Message> _request(Command command, List<int> args) async {
    final frame = encodeRequest(command, args);
    for (var attempt = 0; attempt < attempts; attempt++) {
      if (_closed.isCompleted) throw const ConnectionClosedException();
      final reply = _reply = Completer<Message>();
      _waitingFor = command;
      // Listen for the reply before sending, so that a connection that closes
      // while sending is not reported as an unhandled error.
      final answered = reply.future.timeout(timeout);
      unawaited(answered.then((_) {}, onError: (_) {}));
      try {
        await _link.send(frame);
        return await answered;
      } on TimeoutException {
        _waitingFor = null;
      } on HeadsetException {
        rethrow;
      } on Exception {
        // The link could not send: the connection is gone.
        _waitingFor = null;
        throw const ConnectionClosedException();
      }
    }
    throw NoReplyException(command);
  }

  /// A get reply is a status byte, zero for success, then the value.
  Future<Uint8List> _get(Command command, {int minLength = 1}) async {
    final args = (await request(command)).args;
    if (args.length < 1 + minLength || args[0] != 0) {
      throw UnexpectedReplyException(command);
    }
    return Uint8List.sublistView(args, 1);
  }

  /// A set reply is a 32-bit status, zero for success.
  ///
  /// The OpenRun Pro 2 answers a new language differently: with a status byte,
  /// then the language. [echo] is the value to accept there.
  Future<void> _set(
    Command command, [
    List<int> args = const [],
    int echo = 0,
  ]) async {
    final reply = (await request(command, args)).args;
    if (reply.length < 4) return;
    final status = ByteData.sublistView(reply).getUint32(0, Endian.little);
    if (status == 0 || status == echo << 8) return;
    if (command == Command.deviceConnect && status == 0x400) {
      throw const TooManyDevicesException();
    }
    throw RefusedException(
      'The headset refused the change (status 0x${status.toRadixString(16)}).',
    );
  }

  Future<String> firmware() async => _text(await _get(Command.firmwareGet));

  /// Battery in percent, in steps of 10. Earbuds have two: left, right.
  Future<List<int>> battery() async {
    final levels = await _get(Command.batteryGet);
    return [
      for (final level in levels.take(model.earbuds ? 2 : 1))
        if (level <= 9) (level + 1) * 10,
    ];
  }

  Future<int> caseBattery() async => (await _get(Command.caseBatteryGet))[0];

  /// From 0 to [maxVolume].
  Future<int> volume() async => (await _get(Command.volumeGet))[0];

  Future<bool> playing() async => (await _get(Command.playbackGet))[0] != 0;

  Future<EqualizerState> equalizer() async {
    final reply = await _get(
      model.equalizerV2 ? Command.equalizerV2Get : Command.equalizerGet,
    );
    final preset = Preset.fromCode(reply[0]);
    if (preset != Preset.custom) return EqualizerState(preset);
    // The newer reply has a band count before the bands.
    final raw = reply.skip(model.equalizerV2 ? 2 : 1).take(model.customBands);
    if (raw.length < model.customBands) return EqualizerState(preset);
    return EqualizerState(preset, [for (final gain in raw) gain.toSigned(8)]);
  }

  Future<void> setPreset(Preset preset) =>
      _set(Command.equalizerSet, model.presetArgs(preset));

  /// Switches to the custom preset with these gains, low to high frequency.
  Future<void> setCustomEqualizer(List<int> bands) => _set(
    model.equalizerV2 ? Command.equalizerCustomSet : Command.equalizerSet,
    model.customArgs(bands),
  );

  Future<int> setting(Setting setting) async => (await _get(setting.get))[0];

  Future<void> setSetting(Setting setting, int value) =>
      _set(setting.set, uint32(value), value);

  Future<bool> multipoint() async =>
      (await _get(Command.multipointGet))[0] == 1;

  Future<void> multipointOn() => _set(Command.multipointOn);

  /// Turns multipoint off. The device at [keep] stays connected.
  Future<void> multipointOff({required String keep}) =>
      _set(Command.multipointOff, _addressToWire(keep));

  /// Each entry is an index, the address (6 bytes), whether it is connected,
  /// the length of the name field, and the name field.
  Future<List<RememberedDevice>> rememberedDevices() async {
    final reply = await _get(Command.rememberedDevicesGet);
    final devices = <RememberedDevice>[];
    var pos = 1;
    while (devices.length < reply[0] && pos + 9 <= reply.length) {
      final nameEnd = pos + 9 + reply[pos + 8];
      if (nameEnd > reply.length) break;
      devices.add(
        RememberedDevice(
          address: _addressFromWire(reply.sublist(pos + 1, pos + 7)),
          name: _text(reply.sublist(pos + 9, nameEnd)),
          connected: reply[pos + 7] == 1,
        ),
      );
      pos = nameEnd;
    }
    return devices;
  }

  Future<void> connectDevice(String address) =>
      _set(Command.deviceConnect, _addressToWire(address));

  Future<void> disconnectDevice(String address) =>
      _set(Command.deviceDisconnect, _addressToWire(address));
}
