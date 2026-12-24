// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:shokac/src/protocol/command.dart';
import 'package:shokac/src/protocol/frame.dart';

Uint8List hex(String text) {
  final digits = text.replaceAll(RegExp(r'\s'), '');
  return Uint8List.fromList([
    for (var i = 0; i < digits.length; i += 2)
      int.parse(digits.substring(i, i + 2), radix: 16),
  ]);
}

/// A device list reply with 40 bytes per device, as the OpenRun Pro 2 sends it.
Uint8List deviceListPayload(int count) => encodePayload(0x02, 0x8004, [
  0,
  count,
  for (var i = 0; i < count; i++) ...[
    i,
    ...List.filled(6, 0x10 + i),
    i == 0 ? 1 : 0,
    31,
    ...'Phone $i'.codeUnits,
    ...List.filled(31 - 'Phone $i'.length, 0),
  ],
]);

void main() {
  test('checksum matches the standard check value', () {
    expect(crc16Maxim('123456789'.codeUnits), 0x44c2);
  });

  group('encoding', () {
    test('firmware request matches a capture of the official app', () {
      expect(
        encodeRequest(Command.firmwareGet),
        hex(
          'a55a2c000100000028005ab7 0100000020000000'
          '020000000400000002000000 030000000400000002000000 0400000000000000',
        ),
      );
    });

    test('Classic request matches the example in PROTOCOL.md', () {
      expect(
        encodeRequest(Command.equalizerSet, [8, 0, 0, 0, 0, 0, 0, 0]),
        hex(
          'a55a3400010000003000 0272 0100000028000000'
          '020000000400000001000000 03000000040000000e000000'
          '0400000008000000 0800000000000000',
        ),
      );
    });
  });

  group('decoding', () {
    test('reads the real reply to the Classic request', () {
      final messages = FrameDecoder().feed(
        hex(
          'a55a3000010100002c006ea9 0100000024000000'
          '020000000400000001000000 03000000040000000e800000'
          '0400000004000000 00000000',
        ),
      );
      expect(messages.single.answers(Command.equalizerSet), isTrue);
      expect(messages.single.args, [0, 0, 0, 0]);
    });

    test('every command survives a round trip', () {
      for (final command in Command.values) {
        final message = FrameDecoder().feed(encodeRequest(command, [1, 2]));
        expect(message.single.command, command);
        expect(message.single.args, [1, 2]);
      }
    });

    test('no two commands share a group and code', () {
      final ids = Command.values.map((c) => (c.group, c.code)).toSet();
      expect(ids, hasLength(Command.values.length));
    });

    test('works one byte at a time', () {
      final decoder = FrameDecoder();
      final messages = [
        for (final byte in [
          ...encodeRequest(Command.batteryGet),
          ...encodeRequest(Command.languageGet),
        ])
          ...decoder.feed([byte]),
      ];
      expect(messages.map((m) => m.command), [
        Command.batteryGet,
        Command.languageGet,
      ]);
    });

    test('skips garbage before the preamble', () {
      final messages = FrameDecoder().feed([
        0x00,
        0xff,
        0xa5,
        0x13,
        0xa5,
        ...encodeRequest(Command.batteryGet),
      ]);
      expect(messages.single.command, Command.batteryGet);
    });

    test('drops a message with a bad checksum and carries on', () {
      final bad = encodeRequest(Command.batteryGet);
      bad[10] ^= 1;
      final messages = FrameDecoder().feed([
        ...bad,
        ...encodeRequest(Command.languageGet),
      ]);
      expect(messages.single.command, Command.languageGet);
    });

    test('drops an entry that claims to be too long', () {
      final payload = Uint8List.fromList([
        ...uint32(1),
        ...uint32(500),
        ...List.filled(8, 0),
      ]);
      expect(FrameDecoder().feed(encodeReplyFrames(payload).single), isEmpty);
    });
  });

  group('split messages', () {
    test('five devices make three frames, as seen on the wire', () {
      final frames = encodeReplyFrames(deviceListPayload(5));
      expect(frames.map((f) => f.length), [128, 128, 14]);
      final messages = FrameDecoder().feed(frames.expand((f) => f).toList());
      expect(messages.single.answers(Command.rememberedDevicesGet), isTrue);
      expect(messages.single.args, hasLength(2 + 5 * 40));
    });

    test('a missing frame loses only that message', () {
      final frames = encodeReplyFrames(deviceListPayload(5));
      final messages = FrameDecoder().feed([
        ...frames[0],
        ...frames[2],
        ...encodeRequest(Command.batteryGet),
      ]);
      expect(messages.single.command, Command.batteryGet);
    });

    test('damage in a later frame is caught by the checksum', () {
      final frames = encodeReplyFrames(deviceListPayload(5));
      frames[1][50] ^= 0xff;
      expect(FrameDecoder().feed(frames.expand((f) => f).toList()), isEmpty);
    });
  });
}
