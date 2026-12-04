import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:ds_flutter_client/wire.dart';

void main() {
  test('json invoke encodes to text frame matching wire.ts schema', () {
    final msg = InvokeMessage(
      cmd: 'plugin:app|version',
      callback: 123,
      error: 456,
      payload: IpcPayload.json('"{}"'.trim().isEmpty ? 'null' : jsonEncode({'a': 1})),
      headers: {'x': 'y'},
    );
    final encoded = encodeRendererMessage(msg) as String;
    final parsed = jsonDecode(encoded) as Map<String, dynamic>;
    expect(parsed['type'], 'invoke');
    expect(parsed['cmd'], 'plugin:app|version');
    expect(parsed['callback'], 123);
    expect(parsed['error'], 456);
    expect(parsed['payload']['contentType'], 'application/json');
    expect(parsed['payload']['data'], jsonEncode({'a': 1}));
    expect(parsed['headers'], {'x': 'y'});
  });

  test('raw invoke encodes to binary frame [u32be len][json header][payload]', () {
    final bytes = Uint8List.fromList([1, 2, 3, 0xff]);
    final msg = InvokeMessage(
      cmd: 'fs_write',
      callback: 7,
      error: 9,
      payload: IpcPayload.raw(bytes),
    );
    final frame = encodeRendererMessage(msg) as Uint8List;
    final view = ByteData.sublistView(frame);
    final headerLen = view.getUint32(0, Endian.big);
    final header =
        jsonDecode(utf8.decode(frame.sublist(4, 4 + headerLen))) as Map<String, dynamic>;
    expect(header['wire'], 'invoke-raw');
    expect(header['cmd'], 'fs_write');
    expect(header['callback'], 7);
    expect(header['error'], 9);
    expect(frame.sublist(4 + headerLen), bytes);
  });

  test('decode json result (success and error routes)', () {
    final ok = decodeMainMessage(jsonEncode({
      'type': 'result',
      'callbackId': 111,
      'otherId': 222,
      'body': {'kind': 'json', 'data': '"3.9.2"'},
    }));
    expect(ok.isResult, isTrue);
    expect(ok.callbackId, 111);
    expect(ok.jsonBody, '"3.9.2"');

    final fail = decodeMainMessage(jsonEncode({
      'type': 'result',
      'callbackId': 999, // error id
      'otherId': 111,
      'body': {'kind': 'json', 'data': '"boom"'},
    }));
    expect(fail.isResult, isTrue);
    expect(fail.jsonBody, '"boom"');
  });

  test('decode binary result-raw frame roundtrip', () {
    final payload = Uint8List.fromList([0xde, 0xad, 0xbe, 0xef]);
    final header = utf8.encode(jsonEncode({'wire': 'result-raw', 'callbackId': 5, 'otherId': 6}));
    final frame = Uint8List(4 + header.length + payload.length);
    ByteData.sublistView(frame).setUint32(0, header.length, Endian.big);
    frame.setRange(4, 4 + header.length, header);
    frame.setRange(4 + header.length, frame.length, payload);

    final msg = decodeMainMessage(frame);
    expect(msg.isResult, isTrue);
    expect(msg.callbackId, 5);
    expect(msg.otherId, 6);
    expect(msg.rawBody, payload);
  });

  test('binary frame rejects short/truncated input', () {
    expect(() => decodeMainMessage(Uint8List.fromList([0, 0])), throwsFormatException);
    final bad = Uint8List.fromList([0, 0, 0, 99, 1]);
    expect(() => decodeMainMessage(bad), throwsFormatException);
  });

  test('decode emit-js / callback text frames', () {
    final cb = decodeMainMessage(jsonEncode({
      'type': 'callback',
      'id': 42,
      'body': {'kind': 'json', 'data': '{"n":1}'},
    }));
    expect(cb.isCallback, isTrue);
    expect(cb.id, 42);
    expect(cb.jsonBody, '{"n":1}');
  });
}
