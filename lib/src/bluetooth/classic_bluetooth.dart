// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:typed_data';

import 'package:app_settings/app_settings.dart';
import 'package:flutter_classic_bluetooth/flutter_classic_bluetooth.dart';

import '../headset/link.dart';
import 'bluetooth.dart';

/// "SHOKZ SPP", the service the official app uses for settings.
///
/// The RFCOMM channel is always looked up by this UUID, never hard-coded: a
/// neighbouring channel is for firmware updates.
const _controlService = '0000fef0-0000-1000-8000-00805f9b34fb';

/// The phone's real Bluetooth, through the flutter_classic_bluetooth plugin.
class ClassicBluetooth implements Bluetooth {
  final _plugin = FlutterClassicBluetooth();

  /// The plugin stops any device search before it connects, which takes the
  /// scan permission from Android 12 on. Older versions need nothing at
  /// runtime. They are also the ones where a search needs location, which is
  /// how to tell them apart without another plugin.
  Future<Set<BtcPermission>> get _permissions async => {
    BtcPermission.connect,
    if (!await _plugin.isLocationServiceRequired()) BtcPermission.scan,
  };

  @override
  Future<BluetoothStatus> status() async {
    if (!await _plugin.isSupported()) return BluetoothStatus.unsupported;
    final permission = await _plugin.checkPermissions(
      permissions: await _permissions,
    );
    if (!_isAllowed(permission)) return BluetoothStatus.noPermission;
    return await _plugin.isEnabled()
        ? BluetoothStatus.ready
        : BluetoothStatus.off;
  }

  static bool _isAllowed(BtcPermissionStatus status) =>
      status == BtcPermissionStatus.granted ||
      status == BtcPermissionStatus.notRequired;

  @override
  Future<bool> requestPermission() async => _isAllowed(
    await _plugin.requestPermissions(permissions: await _permissions),
  );

  @override
  Future<void> turnOn() => _plugin.enableBluetooth();

  @override
  Future<void> openBluetoothSettings() =>
      AppSettings.openAppSettings(type: AppSettingsType.bluetooth);

  @override
  Future<void> openAppSettings() => _plugin.openAppSettings();

  @override
  Future<List<PairedHeadset>> pairedHeadsets() async => [
    for (final device in await _plugin.getPairedDevices())
      if (_isShokz(device))
        PairedHeadset(
          address: device.address,
          name: device.name ?? device.address,
        ),
  ];

  static bool _isShokz(BtcDevice device) =>
      (device.name ?? '').toLowerCase().contains('shokz') ||
      device.uuids.any((uuid) => uuid.toLowerCase() == _controlService);

  @override
  Future<String?> phoneName() => _plugin.getAdapterName();

  @override
  Future<HeadsetLink> connect(String address) async {
    final started = Stopwatch()..start();
    try {
      return await _connect(address);
    } on UnreachableException {
      // The headset needs up to two seconds to free the channel after an
      // earlier connection, and refuses right away until then. A headset that
      // is off takes much longer to fail, and isn't worth a second try.
      if (started.elapsed > const Duration(seconds: 2)) rethrow;
      await Future<void>.delayed(const Duration(seconds: 2));
      return _connect(address);
    }
  }

  Future<HeadsetLink> _connect(String address) async {
    try {
      return _Link(
        await _plugin.connect(address: address, uuid: _controlService),
      );
    } on BtcException {
      throw const UnreachableException();
    }
  }
}

class _Link implements HeadsetLink {
  _Link(this._connection);

  final BtcConnection _connection;

  @override
  Stream<Uint8List> get input => _connection.input;

  @override
  Future<void> send(Uint8List data) => _connection.output.add(data);

  @override
  Future<void> close() => _connection.close();
}
