// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:typed_data';

/// An open two-way byte stream to a headset's control service.
abstract interface class HeadsetLink {
  /// Bytes from the headset, in pieces of any size. Ends when the connection
  /// closes, whichever side closed it.
  Stream<Uint8List> get input;

  Future<void> send(Uint8List data);

  Future<void> close();
}
