/// Deep Student WebUI protocol client (Phase 2A).
///
/// - Token auth: `?token=` query param + `Authorization: Bearer` header,
///   mirrors `web/server/auth.ts` (three accepted carriers).
/// - Outbound queue: invokes issued before the socket opens are flushed on
///   open (mirrors `bootstrap.ts` outboundQueue).
/// - Reconnect: exponential backoff 500ms * 1.8^n (±15% jitter), capped 10s;
///   after reconnect all active listeners are re-registered with fresh
///   callback ids; in-flight unanswered invokes are re-sent.
/// - Streaming: `callback` and `channel` frames (id/index/body) are exposed
///   via [onCallback] / [onChannel] / [streamInvoke].
library;

import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:web_socket_channel/io.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

import 'wire.dart';

class InvokeResult {
  final bool ok;
  final String? json; // ResponseBody kind:'json' (raw JSON text)
  final Object? decoded; // json-decoded value of [json]
  final String? error;

  InvokeResult.ok(this.json, this.decoded)
      : ok = true,
        error = null;
  InvokeResult.failure(this.error)
      : ok = false,
        json = null,
        decoded = null;

  @override
  String toString() =>
      ok ? 'ok(${json?.substring(0, json!.length.clamp(0, 200))})' : 'error($error)';
}

/// A pending invoke written to the socket but not yet answered.
class _InFlight {
  final Completer<InvokeResult> completer;
  final String cmd;
  final Object? args;
  final Map<String, String> headers;
  final int callback;
  final int error;
  DateTime sentAt;
  int resendCount = 0;
  _InFlight(this.completer, this.cmd, this.args, this.headers, this.callback, this.error)
      : sentAt = DateTime.now();
}

/// Listener registration replayed on every reconnect with fresh ids.
class _ListenerReg {
  final String event;
  final Object? target;
  final void Function(Object? payload) handler;
  _ListenerReg(this.event, this.target, this.handler);
}

/// One streaming channel: frames carry `id`; a frame without body ends it.
class DsChannel {
  final int id;
  DsChannel(this.id);
  final StreamController<Object?> _controller = StreamController<Object?>();
  bool _done = false;
  Stream<Object?> get stream => _controller.stream;
  bool get isDone => _done;
}

enum DsConnectionState { disconnected, connecting, connected }

class DsProtocolClient {
  /// Base ws url without auth, e.g. `ws://127.0.0.1:1428/api/ws`.
  final String wsUrl;

  /// Auth token (DS_WEB_TOKEN). When set: `?token=` query param + Bearer
  /// header on the upgrade request.
  final String? token;

  final Duration baseBackoff;
  final Duration maxBackoff;

  /// Idle time before an unanswered in-flight invoke is re-sent (A2).
  final Duration inFlightResendAfter;
  final int maxInFlightResends;

  DsConnectionState get state => _state;
  DsConnectionState _state = DsConnectionState.disconnected;

  late final Stream<DsConnectionState> stateStream;
  late final StreamController<DsConnectionState> _stateCtl =
      StreamController<DsConnectionState>.broadcast();

  final void Function(int id, int index, Object? body)? onChannel;
  final void Function(int id, Object? body)? onCallback;

  /// Tauri events delivered as emit-js frames: {type:'emit-js', event, payload}.
  void Function(String event, Object? payload)? onEvent;

  WebSocketChannel? _channel;
  StreamSubscription? _sub;
  Timer? _resendTimer;
  Timer? _reconnectTimer;
  bool _disposed = false;
  bool _everConnected = false;
  int _attempt = 0;
  final Random _rand = Random();

  final Map<int, _InFlight> _pending = {}; // key: callback id
  final Map<int, _InFlight> _pendingByError = {}; // key: error id
  int _nextId = 1;
  final List<Object> _outboundQueue = [];
  final Map<int, DsChannel> _channels = {}; // key: channel id

  DsProtocolClient(
    this.wsUrl, {
    this.token,
    this.baseBackoff = const Duration(milliseconds: 500),
    this.maxBackoff = const Duration(seconds: 10),
    this.inFlightResendAfter = const Duration(seconds: 20),
    this.maxInFlightResends = 3,
    this.onChannel,
    this.onCallback,
    this.onEvent,
  }) {
    stateStream = _stateCtl.stream;
  }

  Uri _buildUri() {
    final uri = Uri.parse(wsUrl);
    if (token == null || token!.isEmpty) return uri;
    return uri.replace(queryParameters: {
      ...uri.queryParameters,
      'token': token,
    });
  }

  Map<String, dynamic>? _buildHeaders() {
    if (token == null || token!.isEmpty) return null;
    return {'Authorization': 'Bearer $token'};
  }

  void _setState(DsConnectionState s) {
    _state = s;
    if (!_stateCtl.isClosed) _stateCtl.add(s);
  }

  /// Connect and keep reconnecting with exponential backoff until [close].
  Future<void> connect() async {
    _disposed = false;
    await _openSocket();
  }

  Future<void> _openSocket() async {
    if (_disposed) return;
    _setState(DsConnectionState.connecting);
    WebSocketChannel channel;
    try {
      channel = IOWebSocketChannel.connect(_buildUri(),
          protocols: const [], headers: _buildHeaders() ?? const {});
      // Bound the handshake: a hung upgrade must not stall the reconnect loop.
      await channel.ready.timeout(const Duration(seconds: 5));
    } catch (_) {
      _scheduleReconnect();
      return;
    }
    _channel = channel;
    _setState(DsConnectionState.connected);
    final firstConnect = !_everConnected;
    _everConnected = true;
    _attempt = 0;
    _sub = channel.stream.listen(
      _onData,
      onDone: _onDisconnected,
      onError: (Object _) => _onDisconnected(),
      cancelOnError: true,
    );
    // Flush queued outbound frames (bootstrap.ts outboundQueue semantics).
    final queued = List<Object>.from(_outboundQueue);
    _outboundQueue.clear();
    for (final frame in queued) {
      channel.sink.add(frame);
    }
    if (!firstConnect) {
      // Reconnect: replay all active listeners with fresh callback ids
      // (bootstrap.ts reconnect semantics — never reuse id 0 / old ids).
      for (final reg in _activeListeners.toList()) {
        _sendListenNow(reg);
      }
    }
    _startResendWatchdog();
  }

  void _scheduleReconnect() {
    if (_disposed) return;
    _setState(DsConnectionState.disconnected);
    _failAllPending('connection closed');
    _attempt += 1;
    var delayMs = baseBackoff.inMilliseconds * pow(1.8, min(_attempt - 1, 12));
    delayMs *= 0.85 + _rand.nextDouble() * 0.30; // ±15% jitter
    if (delayMs > maxBackoff.inMilliseconds) delayMs = maxBackoff.inMilliseconds;
    _reconnectTimer?.cancel();
    _reconnectTimer = Timer(Duration(milliseconds: delayMs.round()), () {
      _reconnectTimer = null;
      _openSocket();
    });
  }

  void _onDisconnected() {
    _sub?.cancel();
    _sub = null;
    _channel = null;
    _resendTimer?.cancel();
    _scheduleReconnect();
  }

  /// Re-send in-flight invokes idle beyond [inFlightResendAfter] (A2).
  void _startResendWatchdog() {
    _resendTimer?.cancel();
    _resendTimer = Timer.periodic(const Duration(seconds: 2), (_) {
      if (!_isOpen) return;
      final now = DateTime.now();
      for (final entry in _pending.values.toList()) {
        if (now.difference(entry.sentAt) >= inFlightResendAfter &&
            entry.resendCount >= maxInFlightResends) {
          // Give up: retries exhausted (host unreachable for too long).
          _pending.remove(entry.callback);
          _pendingByError.remove(entry.error);
          if (!entry.completer.isCompleted) {
            entry.completer.complete(InvokeResult.failure(
                'invoke ${entry.cmd} failed after ${entry.resendCount} resends'));
          }
          continue;
        }
        if (now.difference(entry.sentAt) >= inFlightResendAfter) {
          _sendRaw(_encodeInvoke(
              entry.cmd, entry.args, entry.callback, entry.error, entry.headers));
          entry.sentAt = now;
          entry.resendCount += 1;
        }
      }
    });
  }

  bool get _isOpen => _state == DsConnectionState.connected && _channel != null;

  Object _encodeInvoke(String cmd, Object? args, int callback, int error,
      Map<String, String> headers) {
    final msg = InvokeMessage(
      cmd: cmd,
      callback: callback,
      error: error,
      payload: IpcPayload.json(jsonEncode(args ?? null)),
      headers: headers,
    );
    return encodeRendererMessage(msg);
  }

  void _sendRaw(Object frame) {
    if (_isOpen) {
      _channel!.sink.add(frame);
    } else {
      _outboundQueue.add(frame);
    }
  }

  int _nextCallbackId() {
    // Mirrors preload transformCallback: pseudo-random u32, never 0.
    final v = (DateTime.now().microsecondsSinceEpoch + _nextId++) & 0xffff_ffff;
    return v == 0 ? 1 : v;
  }

  /// Invoke a command. Safe while disconnected: the frame is queued and
  /// flushed on next open; unanswered invokes are re-sent after reconnect /
  /// per the resend watchdog.
  Future<InvokeResult> invoke(String cmd, Object? args,
      {Map<String, String>? headers}) {
    final callback = _nextCallbackId();
    final error = _nextCallbackId();
    final completer = Completer<InvokeResult>();
    final entry =
        _InFlight(completer, cmd, args, headers ?? const {}, callback, error);
    _pending[callback] = entry;
    _pendingByError[error] = entry;
    _sendRaw(_encodeInvoke(cmd, args, callback, error, entry.headers));
    return completer.future;
  }

  /// Invoke with a streaming channel: resolves with the invoke result while
  /// incremental channel frames arrive on the returned stream. Tauri
  /// semantics: the Channel handler id IS the invoke's callback id, and it
  /// travels inside the args. A frame without body ends the stream.
  ({Future<InvokeResult> result, Stream<Object?> stream}) streamInvoke(
      String cmd, Object? args,
      {Map<String, String>? headers}) {
    final callback = _nextCallbackId();
    final error = _nextCallbackId();
    final channel = DsChannel(callback);
    _channels[channel.id] = channel;
    final merged = args is Map
        ? {...args, 'onStream': callback}
        : {'args': args, 'onStream': callback};
    final completer = Completer<InvokeResult>();
    final entry =
        _InFlight(completer, cmd, merged, headers ?? const {}, callback, error);
    _pending[callback] = entry;
    _pendingByError[error] = entry;
    _sendRaw(_encodeInvoke(cmd, merged, callback, error, entry.headers));
    final result = completer.future.whenComplete(() {
      Future.delayed(const Duration(milliseconds: 150), () {
        if (!channel._done) channel._finish();
        _channels.remove(channel.id);
      });
    });
    return (result: result, stream: channel.stream);
  }

  /// Register an event listener (`plugin:event|listen`). Replayed on every
  /// reconnect with a fresh callback id (never 0).
  Future<InvokeResult> listen(
      String event, Object? target, void Function(Object? payload) handler) {
    final reg = _ListenerReg(event, target, handler);
    _activeListeners.add(reg);
    return _sendListenNow(reg);
  }

  final List<_ListenerReg> _activeListeners = [];

  Future<InvokeResult> _sendListenNow(_ListenerReg reg) {
    final callback = _nextCallbackId();
    final error = _nextCallbackId();
    final completer = Completer<InvokeResult>();
    final entry =
        _InFlight(completer, 'plugin:event|listen', null, const {}, callback, error);
    _pending[callback] = entry;
    _pendingByError[error] = entry;
    final args = {'event': reg.event, 'target': reg.target, 'handler': callback};
    _sendRaw(_encodeInvoke('plugin:event|listen', args, callback, error, const {}));
    return completer.future;
  }

  void _onData(dynamic data) {
    final Object payload;
    if (data is String) {
      payload = data;
    } else if (data is List<int>) {
      payload = Uint8List.fromList(data);
    } else {
      return;
    }
    final MainMessage msg;
    try {
      msg = decodeMainMessage(payload);
    } on FormatException {
      return;
    }
    if (msg.isChannel) {
      final id = msg.id;
      if (id == null) return;
      final body = msg.decodeBody();
      onChannel?.call(id, msg.index ?? 0, body);
      final ch = _channels[id];
      if (ch != null) {
        if (msg.jsonBody == null && msg.rawBody == null) {
          ch._finish();
        } else {
          ch._add(body);
        }
      }
      return;
    }
    if (msg.isCallback) {
      final id = msg.id;
      if (id == null) return;
      final body = msg.decodeBody();
      onCallback?.call(id, body);
      _dispatchListener(msg, body);
      return;
    }
    if (msg.type == 'emit-js') {
      final event = msg.event ?? '';
      Object? payload = msg.payloadText;
      if (payload is String) {
        try {
          payload = jsonDecode(payload);
        } catch (_) {}
      }
      onEvent?.call(event, payload);
      _dispatchListener(msg, payload);
      return;
    }
    if (!msg.isResult) return;
    final resultId = msg.callbackId;
    final otherId = msg.otherId;
    var pending = resultId == null ? null : _pending[resultId];
    var isOk = true;
    if (pending == null) {
      // Failure route: server sent callbackId = error, otherId = callback.
      pending = otherId == null ? null : _pendingByError[otherId];
      isOk = false;
    }
    if (pending == null) return;
    _settle(pending, msg, isOk: isOk);
  }

  /// Callback frames carrying a handler id whose registration came from
  /// [listen] are dispatched to that handler. The handler id equals the
  /// `handler` arg of the last sent registration whose event matches the
  /// `event` header carried on the callback frame (upstream sends the event
  /// name in the frame's `event` field when available).
  void _dispatchListener(MainMessage msg, Object? body) {
    final event = msg.event;
    for (final reg in _activeListeners) {
      if (event == null || event == reg.event || event.startsWith('${reg.event}|')) {
        reg.handler(body);
      }
    }
  }

  void _settle(_InFlight pending, MainMessage msg, {required bool isOk}) {
    _pending.remove(pending.callback);
    _pendingByError.remove(pending.error);
    if (pending.completer.isCompleted) return;
    if (isOk) {
      pending.completer.complete(InvokeResult.ok(msg.jsonBody, msg.decodeBody()));
    } else {
      pending.completer
          .complete(InvokeResult.failure(msg.jsonBody ?? 'unknown error'));
    }
  }

  void _failAllPending(String reason) {
    for (final p in _pending.values) {
      if (!p.completer.isCompleted) p.completer.complete(InvokeResult.failure(reason));
    }
    _pending.clear();
    _pendingByError.clear();
  }

  Future<void> close() async {
    _disposed = true;
    _reconnectTimer?.cancel();
    _resendTimer?.cancel();
    _setState(DsConnectionState.disconnected);
    await _sub?.cancel();
    await _channel?.sink.close();
    _failAllPending('client closed');
    await _stateCtl.close();
  }
}

extension on DsChannel {
  void _add(Object? v) {
    if (!_done) _controller.add(v);
  }

  void _finish() {
    if (_done) return;
    _done = true;
    _controller.close();
  }
}
