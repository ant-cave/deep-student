/// Deep Student WebUI wire codec.
///
/// Mirrors `web/shared/wire.ts` (upstream, read-only reference):
/// - Pure JSON messages travel as UTF-8 text frames.
/// - Binary payloads travel as compact binary frames:
///   `[u32be headerByteLength][UTF-8 JSON header][raw payload bytes]`.
library;

import 'dart:convert';
import 'dart:typed_data';

/// Renderer -> Main invoke payload (Tauri-compatible IpcPayload).
class IpcPayload {
  /// 'application/json' (data = JSON text) or 'application/octet-stream' (raw bytes).
  final String contentType;
  final String? json;
  final Uint8List? raw;

  const IpcPayload.json(String this.json)
      : contentType = 'application/json',
        raw = null;
  const IpcPayload.raw(Uint8List this.raw)
      : contentType = 'application/octet-stream',
        json = null;

  bool get isRaw => contentType == 'application/octet-stream';
}

/// Outgoing renderer message (`RendererToMain` subset: invoke).
class InvokeMessage {
  final String cmd;
  final int callback;
  final int error;
  final IpcPayload payload;
  final Map<String, String> headers;

  InvokeMessage({
    required this.cmd,
    required this.callback,
    required this.error,
    required this.payload,
    Map<String, String>? headers,
  }) : headers = headers ?? const {};

  Map<String, dynamic> toJson() => {
        'type': 'invoke',
        'cmd': cmd,
        'callback': callback,
        'error': error,
        'payload': payload.isRaw
            ? {'contentType': 'application/octet-stream'}
            : {'contentType': 'application/json', 'data': payload.json},
        'headers': headers,
      };
}

/// Incoming main -> renderer messages (`MainToRenderer`).
class MainMessage {
  final String type; // result | listen-js | emit-js | callback | channel | window-drag-start
  final int? callbackId;
  final int? otherId;
  final int? id;
  final int? index;
  final String? event;
  final String? payloadText; // emit-js payload
  final String? jsonBody; // ResponseBody kind:'json'
  final Uint8List? rawBody; // ResponseBody kind:'raw'

  MainMessage._({
    required this.type,
    this.callbackId,
    this.otherId,
    this.id,
    this.index,
    this.event,
    this.payloadText,
    this.jsonBody,
    this.rawBody,
  });

  bool get isResult => type == 'result';
  bool get isCallback => type == 'callback';
  bool get isChannel => type == 'channel';

  /// Decoded body value for json-kind bodies (result / callback / channel).
  Object? decodeBody() {
    if (jsonBody == null) return null;
    try {
      return jsonDecode(jsonBody!);
    } catch (_) {
      return jsonBody;
    }
  }

  factory MainMessage.fromJson(Map<String, dynamic> parsed) {
    final body = parsed['body'] as Map<String, dynamic>?;
    return MainMessage._(
      type: parsed['type'] as String,
      callbackId: (parsed['callbackId'] as num?)?.toInt(),
      otherId: (parsed['otherId'] as num?)?.toInt(),
      id: (parsed['id'] as num?)?.toInt(),
      index: (parsed['index'] as num?)?.toInt(),
      event: parsed['event'] as String?,
      payloadText: parsed['payload'] as String?,
      jsonBody: body != null && body['kind'] == 'json' ? body['data'] as String? : null,
      rawBody: body != null && body['kind'] == 'raw' && body['data'] is Uint8List
          ? body['data'] as Uint8List
          : null,
    );
  }
}

/// Encode an invoke message to a WS payload: text frame (JSON string) for
/// application/json invokes, binary frame for octet-stream invokes.
Object encodeRendererMessage(InvokeMessage message) {
  if (message.payload.isRaw) {
    final header = utf8.encode(jsonEncode({
      'wire': 'invoke-raw',
      'cmd': message.cmd,
      'callback': message.callback,
      'error': message.error,
      'headers': message.headers,
    }));
    final payload = message.payload.raw!;
    final frame = Uint8List(4 + header.length + payload.length);
    final view = ByteData.sublistView(frame);
    view.setUint32(0, header.length, Endian.big);
    frame.setRange(4, 4 + header.length, header);
    frame.setRange(4 + header.length, frame.length, payload);
    return frame;
  }
  return jsonEncode(message.toJson());
}

/// Decode a main -> renderer message from a WS text (String) or binary frame.
MainMessage decodeMainMessage(Object data) {
  if (data is String) {
    return MainMessage.fromJson(jsonDecode(data) as Map<String, dynamic>);
  }
  final frame = data is Uint8List ? data : Uint8List.fromList(data as List<int>);
  if (frame.length < 4) {
    throw FormatException('binary wire frame shorter than 4-byte header length');
  }
  final view = ByteData.sublistView(frame);
  final headerLen = view.getUint32(0, Endian.big);
  if (headerLen > frame.length - 4) {
    throw FormatException(
        'binary wire frame header length ($headerLen) exceeds frame size (${frame.length})');
  }
  final header =
      jsonDecode(utf8.decode(frame.sublist(4, 4 + headerLen))) as Map<String, dynamic>;
  final payload = Uint8List.fromList(frame.sublist(4 + headerLen));
  switch (header['wire'] as String) {
    case 'result-raw':
      return MainMessage._(
        type: 'result',
        callbackId: (header['callbackId'] as num).toInt(),
        otherId: (header['otherId'] as num).toInt(),
        rawBody: payload,
      );
    case 'callback-raw':
      return MainMessage._(
          type: 'callback', id: (header['id'] as num).toInt(), rawBody: payload);
    case 'channel-raw':
      return MainMessage._(
        type: 'channel',
        id: (header['id'] as num).toInt(),
        index: (header['index'] as num).toInt(),
        rawBody: payload,
      );
    default:
      throw FormatException('unknown binary main wire type: ${header['wire']}');
  }
}
