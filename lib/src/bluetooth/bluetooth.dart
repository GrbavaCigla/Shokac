// SPDX-License-Identifier: GPL-3.0-or-later
import '../headset/link.dart';

enum BluetoothStatus { unsupported, noPermission, off, ready }

/// A Shokz headset paired with this phone.
class PairedHeadset {
  const PairedHeadset({required this.address, required this.name});

  final String address;
  final String name;
}

/// The headset could not be reached.
class UnreachableException implements Exception {
  const UnreachableException();

  @override
  String toString() =>
      'Could not reach the headset. Check that it is on and nearby.';
}

/// The phone's Bluetooth.
abstract interface class Bluetooth {
  Future<BluetoothStatus> status();

  /// Asks for the permission. False if the user, or the system on the user's
  /// earlier answer, said no.
  Future<bool> requestPermission();

  /// Asks the user to turn Bluetooth on. Check [status] afterwards.
  Future<void> turnOn();

  Future<void> openBluetoothSettings();

  Future<void> openAppSettings();

  Future<List<PairedHeadset>> pairedHeadsets();

  /// The name this phone shows to other devices.
  Future<String?> phoneName();

  /// Opens the control connection, or throws an [UnreachableException].
  Future<HeadsetLink> connect(String address);
}
