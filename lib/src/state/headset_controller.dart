// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../bluetooth/bluetooth.dart';
import '../headset/client.dart';
import '../headset/model.dart';
import '../protocol/command.dart';
import '../protocol/frame.dart';
import 'band_store.dart';

enum LinkStatus { connecting, connected, disconnected }

/// One headset as the screen shows it: the connection and the last known value
/// of everything on it. A value is null until it was read, and stays null if
/// the headset doesn't answer for it.
///
/// Changes show at once and are then read back, so the screen ends up with
/// what the headset really did. They throw a [HeadsetException] on failure.
class HeadsetController extends ChangeNotifier {
  HeadsetController({
    required this.headset,
    required this._bluetooth,
    required this._store,
    this._replyTimeout = const Duration(seconds: 2),
  }) : model = HeadsetModel.forName(headset.name) {
    _customBands = List.filled(model.customBands, 0);
  }

  final PairedHeadset headset;
  final HeadsetModel model;
  final Bluetooth _bluetooth;
  final BandStore _store;
  final Duration _replyTimeout;

  HeadsetClient? _client;
  bool _connecting = false;
  bool _disposed = false;

  /// Reads the headset left unanswered. Asking takes seconds each time, so
  /// they are not repeated while connected.
  final _unanswered = <Object>{};

  LinkStatus get status => _status;
  LinkStatus _status = LinkStatus.connecting;

  /// Why the headset is disconnected.
  Object? get error => _error;
  Object? _error;

  String? get firmware => _firmware;
  String? _firmware;

  /// Percent; left and right for earbuds.
  List<int>? get battery => _battery;
  List<int>? _battery;

  int? get caseBattery => _caseBattery;
  int? _caseBattery;

  /// From 0 to [maxVolume].
  int? get volume => _volume;
  int? _volume;

  bool? get playing => _playing;
  bool? _playing;

  EqualizerState? get equalizer => _equalizer;
  EqualizerState? _equalizer;

  /// The gains the custom preset has, or will have once it is picked.
  List<int> get customBands => _customBands;
  late List<int> _customBands;

  bool? get multipoint => _multipoint;
  bool? _multipoint;

  List<RememberedDevice> get devices => _devices;
  List<RememberedDevice> _devices = const [];

  int? setting(Setting setting) => _settings[setting];
  final _settings = <Setting, int>{};

  String? _phoneName;

  /// This phone's entry among [devices], or null if it can't be told apart.
  ///
  /// Android does not let apps read the phone's own Bluetooth address, so it
  /// is found by name.
  RememberedDevice? get thisPhone {
    final connected = devices.where((device) => device.connected).toList();
    if (connected.length == 1) return connected.single;
    final named = connected.where((d) => _isPhoneName(d.name)).toList();
    return named.length == 1 ? named.single : null;
  }

  bool _isPhoneName(String name) {
    final phone = _phoneName;
    if (phone == null) return false;
    // The headset cuts names to the 30 bytes that fit its name field.
    final cut = utf8.encode(name).length >= 29;
    return name == phone || cut && phone.startsWith(name.replaceAll('�', ''));
  }

  @override
  void dispose() {
    _disposed = true;
    unawaited(_client?.close());
    super.dispose();
  }

  void _changed() {
    if (!_disposed) notifyListeners();
  }

  Future<void> connect() async {
    if (_connecting || _client != null) return;
    _connecting = true;
    _status = LinkStatus.connecting;
    _error = null;
    _unanswered.clear();
    _changed();
    try {
      _phoneName = await _bluetooth.phoneName();
      final saved = await _store.load(headset.address);
      if (saved?.length == model.customBands) _customBands = saved!;
      final link = await _bluetooth.connect(headset.address);
      if (_disposed) return await link.close();
      final client = HeadsetClient(link, model, timeout: _replyTimeout);
      _client = client;
      unawaited(client.closed.then((_) => _onClosed(client)));
      client.notifications.listen(_onNotification);
      // Like the official app, ask for the firmware first. A headset that
      // doesn't answer this does not speak the protocol.
      _firmware = await client.firmware();
      _status = LinkStatus.connected;
      _changed();
    } on Exception catch (error) {
      return await _disconnect(error);
    } finally {
      _connecting = false;
    }
    await refresh();
  }

  Future<void> _disconnect(Object error) async {
    final client = _client;
    _client = null;
    _status = LinkStatus.disconnected;
    _error ??= error;
    _changed();
    await client?.close();
  }

  void _onClosed(HeadsetClient client) {
    if (client != _client || _disposed) return;
    unawaited(_disconnect(const ConnectionClosedException()));
  }

  void _onNotification(Message message) {
    final read = switch (message.command) {
      Command.volumeNotify => _readVolume(),
      Command.playbackNotify => _readPlaying(),
      Command.equalizerNotify => _readEqualizer(),
      Command.devicesNotify => _readDevices(),
      Command.mediaSourceNotify => _readSetting(Setting.mediaSource),
      _ => null,
    };
    if (read != null) unawaited(_ignoreClosed(read));
  }

  /// A lost connection is handled in [_onClosed]; nobody waits for this one.
  Future<void> _ignoreClosed(Future<void> read) async {
    try {
      await read;
    } on ConnectionClosedException {
      return;
    }
  }

  /// Reads everything again.
  Future<void> refresh() => _ignoreClosed(_readAll());

  /// Reads what changes while listening. The OpenRun Pro 2 was never seen
  /// reporting these by itself, so the screen asks every few seconds.
  Future<void> refreshPlayback() async {
    if (_refreshingPlayback || _status != LinkStatus.connected) return;
    _refreshingPlayback = true;
    try {
      await _ignoreClosed(_readPlayback());
    } finally {
      _refreshingPlayback = false;
    }
  }

  bool _refreshingPlayback = false;

  Future<void> _readPlayback() async {
    await _readPlaying();
    await _readVolume();
  }

  Future<void> _readPlaying() =>
      _read('playing', (client) async => _playing = await client.playing());

  Future<void> _readVolume() =>
      _read('volume', (client) async => _volume = await client.volume());

  Future<void> _readAll() async {
    await _read('battery', (client) async => _battery = await client.battery());
    if (model.earbuds) {
      await _read(
        'case battery',
        (client) async => _caseBattery = await client.caseBattery(),
      );
    }
    await _readPlayback();
    await _readEqualizer();
    await _readDevices();
    for (final setting in Setting.values) {
      if (model.settings.contains(setting)) await _readSetting(setting);
    }
  }

  /// True if the headset answered.
  Future<bool> _read(
    Object what,
    Future<void> Function(HeadsetClient client) read,
  ) async {
    final client = _client;
    if (client == null || _unanswered.contains(what)) return false;
    try {
      await read(client);
      _changed();
      return true;
    } on NoReplyException {
      _unanswered.add(what);
    } on UnexpectedReplyException {
      // Keep the last known value.
    }
    return false;
  }

  Future<bool> _readEqualizer() => _read('equalizer', (client) async {
    final equalizer = _equalizer = await client.equalizer();
    final bands = equalizer.bands;
    if (bands != null && !listEquals(bands, _customBands)) {
      _customBands = bands;
      await _store.save(headset.address, bands);
    }
  });

  /// True if the headset answered both.
  Future<bool> _readDevices() async {
    final multipoint = await _read(
      'multipoint',
      (client) async => _multipoint = await client.multipoint(),
    );
    final devices = await _read(
      'devices',
      (client) async => _devices = await client.rememberedDevices(),
    );
    return multipoint && devices;
  }

  Future<bool> _readSetting(Setting setting) => _read(
    setting,
    (client) async => _settings[setting] = await client.setting(setting),
  );

  /// Sends a change, then reads back what became of it. [confirm] does that,
  /// and is true if the headset now has the change.
  ///
  /// That decides, not the reply: the headset can apply a change and still
  /// answer with something other than success, or not at all.
  Future<void> _write(
    Future<void> Function(HeadsetClient client) write,
    Future<bool> Function() confirm,
  ) async {
    final client = _client;
    if (client == null) throw const ConnectionClosedException();
    _changed();
    HeadsetException? failure;
    try {
      await write(client);
    } on HeadsetException catch (error) {
      failure = error;
    }
    var confirmed = false;
    await _ignoreClosed(confirm().then((value) => confirmed = value));
    if (failure == null) return;
    debugPrint('Change ${confirmed ? 'applied anyway' : 'failed'}: $failure');
    if (!confirmed) throw failure;
  }

  Future<void> setPreset(Preset preset) {
    if (preset == Preset.custom) return setCustomBands(_customBands);
    _equalizer = EqualizerState(preset);
    return _write(
      (client) => client.setPreset(preset),
      () async => await _readEqualizer() && _equalizer?.preset == preset,
    );
  }

  Future<void> setCustomBands(List<int> bands) async {
    _customBands = bands;
    _equalizer = EqualizerState(Preset.custom, bands);
    await _write(
      (client) => client.setCustomEqualizer(bands),
      () async =>
          await _readEqualizer() && listEquals(_equalizer?.bands, bands),
    );
    await _store.save(headset.address, _customBands);
  }

  Future<void> setSetting(Setting setting, int value) async {
    _settings[setting] = value;
    // The official app turns head tracking off along with Dolby Atmos.
    final stopTracking =
        setting == Setting.dolbyAtmos &&
        value == 0 &&
        model.settings.contains(Setting.headTracking);
    if (stopTracking) _settings[Setting.headTracking] = 0;
    await _write(
      (client) => client.setSetting(setting, value),
      () async => await _readSetting(setting) && _settings[setting] == value,
    );
    if (stopTracking) await setSetting(Setting.headTracking, 0);
  }

  Future<void> multipointOn() {
    _multipoint = true;
    return _write(
      (client) => client.multipointOn(),
      () async => await _readDevices() && _multipoint == true,
    );
  }

  /// Turns multipoint off, leaving only [keep] connected.
  Future<void> multipointOff({required RememberedDevice keep}) {
    _multipoint = false;
    return _write(
      (client) => client.multipointOff(keep: keep.address),
      () async => await _readDevices() && _multipoint == false,
    );
  }

  Future<void> connectDevice(RememberedDevice device) => _write(
    (client) => client.connectDevice(device.address),
    () async => await _readDevices() && _isConnected(device),
  );

  Future<void> disconnectDevice(RememberedDevice device) => _write(
    (client) => client.disconnectDevice(device.address),
    () async => await _readDevices() && !_isConnected(device),
  );

  bool _isConnected(RememberedDevice device) =>
      _devices.any((d) => d.address == device.address && d.connected);
}
