// SPDX-License-Identifier: GPL-3.0-or-later

/// Wire format of the Shokz control protocol, ported from shokzctl.
///
/// A message travels in one or more frames. All numbers are little-endian.
///
///     offset  size  field
///     0       2     preamble, bytes A5 5A
///     2       2     length of the frame's data (everything after offset 8)
///     4       1     number of frames the message is split into
///     5       1     this frame's number: 1, 2, ... (the app sends 0)
///     6       2     reserved, zero
///     8       ...   data
///
/// The first frame's data starts with the length and the CRC-16/MAXIM of the
/// whole payload, 2 bytes each. Later frames carry only more payload. The
/// headset puts at most 120 data bytes in a frame.
///
/// The payload is a tree of tag (4 bytes), length (4 bytes), value entries.
/// Tag 1 holds tag 2 (group), tag 3 (command code) and tag 4 (arguments).
library;

import 'dart:typed_data';

import 'command.dart';

const _preamble0 = 0xa5;
const _preamble1 = 0x5a;
const _headerLength = 8;
const _maxSaneFrame = 4096;

const _tagContainer = 1;
const _tagGroup = 2;
const _tagCode = 3;
const _tagArgs = 4;

/// What the headset puts in one frame at most.
const maxFrameData = 120;

/// One decoded message.
class Message {
  const Message(this.group, this.code, this.args);

  final int group;
  final int code;
  final Uint8List args;

  bool get isReply => code & responseMask != 0;

  /// The command this is or, for a reply, the command it answers.
  Command? get command => Command.lookup(group, code & ~responseMask);

  bool answers(Command request) =>
      group == request.group && code == request.replyCode;

  @override
  String toString() {
    final name = command?.name ?? 'unknown';
    final hex = args.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
    return 'Message($name${isReply ? ' reply' : ''} '
        '0x${group.toRadixString(16)}/0x${code.toRadixString(16)} args=$hex)';
  }
}

/// CRC-16/MAXIM: polynomial 0x8005 reflected, initial value 0, inverted output.
int crc16Maxim(List<int> data) {
  var crc = 0;
  for (final byte in data) {
    crc ^= byte;
    for (var bit = 0; bit < 8; bit++) {
      crc = crc & 1 != 0 ? (crc >> 1) ^ 0xa001 : crc >> 1;
    }
  }
  return crc ^ 0xffff;
}

Uint8List uint16(int value) =>
    Uint8List(2)..buffer.asByteData().setUint16(0, value, Endian.little);

Uint8List uint32(int value) =>
    Uint8List(4)..buffer.asByteData().setUint32(0, value, Endian.little);

Uint8List _entry(int tag, List<int> value) =>
    Uint8List.fromList([...uint32(tag), ...uint32(value.length), ...value]);

Uint8List encodePayload(int group, int code, [List<int> args = const []]) =>
    _entry(_tagContainer, [
      ..._entry(_tagGroup, uint32(group)),
      ..._entry(_tagCode, uint32(code)),
      ..._entry(_tagArgs, args),
    ]);

Uint8List _frame(List<int> data, int count, int number) => Uint8List.fromList([
  _preamble0,
  _preamble1,
  ...uint16(data.length),
  count,
  number,
  0,
  0,
  ...data,
]);

List<int> _withChecksum(Uint8List payload) => [
  ...uint16(payload.length),
  ...uint16(crc16Maxim(payload)),
  ...payload,
];

/// Encodes a request the way the official app does: one frame, numbered 0.
Uint8List encodeRequest(Command command, [List<int> args = const []]) => _frame(
  _withChecksum(encodePayload(command.group, command.code, args)),
  1,
  0,
);

/// Splits a payload into frames numbered from 1, the way the headset replies.
List<Uint8List> encodeReplyFrames(Uint8List payload) {
  final body = _withChecksum(payload);
  final count = (body.length / maxFrameData).ceil();
  return [
    for (var i = 0; i < count; i++)
      _frame(
        body.skip(i * maxFrameData).take(maxFrameData).toList(),
        count,
        i + 1,
      ),
  ];
}

Map<int, Uint8List> _parseEntries(Uint8List data) {
  final view = ByteData.sublistView(data);
  final entries = <int, Uint8List>{};
  var pos = 0;
  while (pos + 8 <= data.length) {
    final tag = view.getUint32(pos, Endian.little);
    final length = view.getUint32(pos + 4, Endian.little);
    pos += 8;
    if (pos + length > data.length) {
      throw FormatException('entry $tag runs past the end of the payload');
    }
    entries[tag] = Uint8List.sublistView(data, pos, pos + length);
    pos += length;
  }
  return entries;
}

Message decodePayload(Uint8List payload) {
  final container = _parseEntries(payload)[_tagContainer];
  if (container == null) throw const FormatException('no container entry');
  final entries = _parseEntries(container);

  int number(int tag) {
    final value = entries[tag];
    if (value == null || value.length != 4) {
      throw FormatException('entry $tag is missing or has the wrong size');
    }
    return ByteData.sublistView(value).getUint32(0, Endian.little);
  }

  return Message(
    number(_tagGroup),
    number(_tagCode),
    entries[_tagArgs] ?? Uint8List(0),
  );
}

/// A message whose frames have not all arrived yet.
class _Partial {
  _Partial(this.count, this.length, this.crc);

  final int count;
  final int length;
  final int crc;
  final data = <int>[];
  int next = 2;
}

/// Turns the byte stream from the headset into messages.
///
/// Takes pieces of any size. Damaged frames are dropped, and reading picks up
/// again at the next preamble.
class FrameDecoder {
  final _buffer = <int>[];
  _Partial? _partial;

  List<Message> feed(List<int> data) {
    _buffer.addAll(data);
    final messages = <Message>[];
    while (true) {
      _skipToPreamble();
      if (_buffer.length < _headerLength) return messages;
      final length = _buffer[2] | _buffer[3] << 8;
      if (length > _maxSaneFrame) {
        _buffer.removeRange(0, 2);
        continue;
      }
      final end = _headerLength + length;
      if (_buffer.length < end) return messages;
      final count = _buffer[4];
      final number = _buffer[5];
      final body = _buffer.sublist(_headerLength, end);
      _buffer.removeRange(0, end);
      final message = _take(count, number, body);
      if (message != null) messages.add(message);
    }
  }

  void _skipToPreamble() {
    var start = 0;
    while (start < _buffer.length) {
      if (_buffer[start] == _preamble0) {
        // An A5 at the very end may be the first half of a preamble.
        if (start + 1 == _buffer.length) break;
        if (_buffer[start + 1] == _preamble1) break;
      }
      start++;
    }
    _buffer.removeRange(0, start);
  }

  Message? _take(int count, int number, List<int> data) {
    if (number <= 1) {
      _partial = null;
      if (data.length < 4) return null;
      final length = data[0] | data[1] << 8;
      final crc = data[2] | data[3] << 8;
      final body = data.sublist(4);
      if (count <= 1) return _finish(body, length, crc);
      _partial = _Partial(count, length, crc)..data.addAll(body);
      return null;
    }

    final partial = _partial;
    if (partial == null || number != partial.next || count != partial.count) {
      _partial = null;
      return null;
    }
    partial.data.addAll(data);
    partial.next++;
    if (number < count) return null;
    _partial = null;
    return _finish(partial.data, partial.length, partial.crc);
  }

  Message? _finish(List<int> body, int length, int crc) {
    if (body.length < length) return null;
    final payload = Uint8List.fromList(body.sublist(0, length));
    if (crc16Maxim(payload) != crc) return null;
    try {
      return decodePayload(payload);
    } on FormatException {
      return null;
    }
  }
}
