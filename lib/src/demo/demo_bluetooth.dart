// SPDX-License-Identifier: GPL-3.0-or-later
import '../bluetooth/bluetooth.dart';
import '../headset/link.dart';
import '../headset/model.dart';
import 'simulated_headset.dart';

/// Bluetooth with simulated headsets on the other end.
class DemoBluetooth implements Bluetooth {
  DemoBluetooth({
    this.names = const ['OpenRun Pro 2 by Shokz'],
    this.replyDelay = const Duration(milliseconds: 40),
  });

  final List<String> names;
  final Duration replyDelay;

  BluetoothStatus current = BluetoothStatus.ready;
  bool reachable = true;

  /// The headset of the latest connection.
  SimulatedHeadset? headset;

  @override
  Future<BluetoothStatus> status() async => current;

  @override
  Future<bool> requestPermission() async {
    current = BluetoothStatus.ready;
    return true;
  }

  @override
  Future<void> turnOn() async => current = BluetoothStatus.ready;

  @override
  Future<void> openBluetoothSettings() async {}

  @override
  Future<void> openAppSettings() async {}

  @override
  Future<List<PairedHeadset>> pairedHeadsets() async => [
    for (final (index, name) in names.indexed)
      PairedHeadset(address: '00:00:00:00:00:0$index', name: name),
  ];

  @override
  Future<String?> phoneName() async => 'Demo phone';

  @override
  Future<HeadsetLink> connect(String address) async {
    if (!reachable) throw const UnreachableException();
    final name = names[int.parse(address.substring(address.length - 1))];
    return headset =
        SimulatedHeadset(model: HeadsetModel.forName(name), delay: replyDelay)
          ..devices.addAll([
            SimulatedDevice('Demo phone', [1, 0, 0, 0, 0, 0], connected: true),
            SimulatedDevice('Demo laptop', [2, 0, 0, 0, 0, 0], connected: true),
            SimulatedDevice('Demo tablet', [3, 0, 0, 0, 0, 0]),
          ])
          ..bands = List.filled(HeadsetModel.forName(name).customBands, 0);
  }
}
