/// B9 方案A：本地内核控制器。
///
/// 封装「资产 HTTP 托管 → WebView 加载 dist → 等待 Worker Host 就绪 → invoke」
/// 全链路。就绪判定沿用 spike 验证过的等价信号：`plugin:app|version` invoke 成功
/// 返回版本号（dstu-worker-loaded 是 worker→supervisor 的 postMessage，不进 console，
/// 无法直接观测；见 ~/ds_spike/FEASIBILITY.md）。
///
/// 本地/远程同一接口：实现 [DsHostHandle]，与远程 [DsProtocolClient] 可互换
/// （HostSelector 按模式二选一，不双活）。
library;

import 'dart:async';

import 'package:webview_flutter/webview_flutter.dart';

import 'package:flutter/material.dart';

import '../client.dart' show DsConnectionState, InvokeResult;
import 'dist_assets.dart';
import 'host_handle.dart';

/// 本地内核启动结果。
class LocalStartResult {
  final bool ok;
  final String? version;
  final String? error;

  const LocalStartResult.ok(this.version)
      : ok = true,
        error = null;
  const LocalStartResult.failure(this.error)
      : ok = false,
        version = null;
}

/// 就绪探测函数（注入以便单测；真机用 WebView JS 轮询实现）。
typedef HostProbe = Future<String?> Function();

/// 就绪探测实现工厂（真机：在 WebView 内轮询 Tauri 兼容桥）。
HostProbe defaultWebViewProbe(WebViewController controller) {
  const js = '''
    (async () => {
      for (let i = 0; i < 15; i++) {
        try {
          const it = window.__TAURI_INTERNALS__;
          if (it && it.invoke) {
            const v = await it.invoke('plugin:app|version', {});
            if (v) return String(v);
          }
        } catch (e) { /* host 未就绪，继续等 */ }
        await new Promise(r => setTimeout(r, 2000));
      }
      return null;
    })()
  ''';
  return () async {
    try {
      final v = await controller.runJavaScriptReturningResult(js);
      final s = v.toString();
      if (s.isEmpty || s == 'null' || s == 'TIMEOUT') return null;
      return s;
    } catch (_) {
      return null;
    }
  };
}

/// 本地 Host 控制器。
class LocalHostController implements DsHostHandle {
  final AssetServeServer _assets = AssetServeServer();
  final Duration readyTimeout;

  WebViewController? _webviewController;
  bool _disposed = false;
  String? _version;
  final StreamController<DsConnectionState> _stateCtl =
      StreamController<DsConnectionState>.broadcast();

  @override
  DsConnectionState get state => _state;
  DsConnectionState _state = DsConnectionState.disconnected;

  @override
  Stream<DsConnectionState> get stateStream => _stateCtl.stream;

  String? get version => _version;

  LocalHostController({this.readyTimeout = const Duration(seconds: 120)});

  void _setState(DsConnectionState s) {
    _state = s;
    if (!_stateCtl.isClosed) _stateCtl.add(s);
  }

  /// 启动：资产托管 → WebView 加载 dist → 轮询等就绪。
  ///
  /// [probe] 注入点：单测传 fake；默认为 null 时内部创建 WebView。
  Future<LocalStartResult> start({HostProbe? probe}) async {
    if (_disposed) return const LocalStartResult.failure('controller disposed');
    _setState(DsConnectionState.connecting);
    try {
      await _assets.start();
      final controller = _webviewController ??= _createWebview();
      final p = probe ?? defaultWebViewProbe(controller);
      await controller.loadRequest(Uri.parse('${_assets.baseUrl}/index.html'));
      final deadline = DateTime.now().add(readyTimeout);
      while (DateTime.now().isBefore(deadline)) {
        final v = await p();
        if (v != null) {
          _version = v;
          _setState(DsConnectionState.connected);
          return LocalStartResult.ok(v);
        }
        await Future<void>.delayed(const Duration(seconds: 2));
        if (_disposed) return const LocalStartResult.failure('controller disposed');
      }
      await stop();
      _setState(DsConnectionState.disconnected);
      return LocalStartResult.failure(
          '本地内核就绪超时（${readyTimeout.inSeconds}s）：Worker Host 未响应 plugin:app|version');
    } catch (e) {
      _setState(DsConnectionState.disconnected);
      await stop();
      return LocalStartResult.failure('本地内核启动失败: $e');
    }
  }

  WebViewController _createWebview() {
    final controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(const Color(0xFF121212));
    return controller;
  }

  @override
  Future<InvokeResult> invoke(String cmd, Object? args,
      {Map<String, String>? headers}) async {
    if (_state != DsConnectionState.connected || _webviewController == null) {
      return InvokeResult.failure('local host not ready');
    }
    // Tauri 兼容桥：payload = {args}（上游 mobile-shell invoke 语义）。
    final payload = args is Map<String, dynamic> ? args : <String, dynamic>{'args': args};
    final js = '''
      (async () => {
        try {
          const v = await window.__TAURI_INTERNALS__.invoke(${_jsString(cmd)},
            JSON.parse(${_jsString(_jsonEncode(payload))}));
          return JSON.stringify({ok: true, data: v === undefined ? null : v});
        } catch (e) {
          return JSON.stringify({ok: false, error: String(e)});
        }
      })()
    ''';
    try {
      final raw = await _webviewController!.runJavaScriptReturningResult(js);
      return _parseInvokeReply(raw);
    } catch (e) {
      return InvokeResult.failure('local invoke JS error: $e');
    }
  }

  @override
  ({Future<InvokeResult> result, Stream<Object?> stream}) streamInvoke(
      String cmd, Object? args,
      {Map<String, String>? headers}) {
    // MVP 限制：本地桥一次性 invoke，通道帧不经 JS bridge 回传（FEASIBILITY.md
    // 「高频流式建议 WebView 内直接渲染」）。流式命令本地模式下由上层直接用
    // 本地内核 UI 承载；此处返回单帧流保持接口同构。
    final ctl = StreamController<Object?>();
    final result = invoke(cmd, args, headers: headers).then((r) {
      Future<void>.delayed(const Duration(milliseconds: 150), () {
        if (!ctl.isClosed) ctl.close();
      });
      return r;
    });
    return (result: result, stream: ctl.stream);
  }

  @override
  Future<InvokeResult> listen(
      String event, Object? target, void Function(Object? payload) handler) {
    // MVP：本地模式暂不支持跨桥事件订阅（emit-js 帧），占位返回成功。
    return Future.value(InvokeResult.ok('{"kind":"json","payload":{"ok":true}}',
        <String, dynamic>{'ok': true}));
  }

  @override
  Future<void> close() async {
    _disposed = true;
    await stop();
    _setState(DsConnectionState.disconnected);
    await _stateCtl.close();
  }

  Future<void> stop() async {
    await _assets.stop();
    _webviewController = null;
  }

  InvokeResult _parseInvokeReply(Object? raw) {
    final s = raw?.toString() ?? '';
    if (s.isEmpty || s == 'null') return InvokeResult.failure('local invoke: empty reply');
    try {
      final decoded = _jsonDecode(s) as Map<dynamic, dynamic>;
      if (decoded['ok'] == true) {
        final json = _jsonEncode(decoded['data']);
        return InvokeResult.ok(json, decoded['data']);
      }
      return InvokeResult.failure('local invoke: ${decoded['error']}');
    } catch (e) {
      return InvokeResult.failure('local invoke: bad reply $s');
    }
  }
}

/// JSON 编解码（间接层，便于注入 fake 的单测不依赖 dart:convert 细节）。
String _jsonEncode(Object? v) => _JsonBridge.encode(v);
dynamic _jsonDecode(String s) => _JsonBridge.decode(s);
String _jsString(String s) => _JsonBridge.jsString(s);

class _JsonBridge {
  static String encode(Object? v) => v == null ? 'null' : _enc(v);
  static String _enc(Object? v) {
    if (v is String) return '"${v.replaceAll(r'\', r'\\').replaceAll('"', r'\"')}"';
    if (v is num || v is bool) return v.toString();
    if (v is Map) {
      return '{${v.entries.map((e) => '"${e.key}":${_enc(e.value)}').join(',')}}';
    }
    if (v is Iterable) return '[${v.map(_enc).join(',')}]';
    return '"$v"';
  }

  static dynamic decode(String s) => _dec(s, 0).value;
  static ({dynamic value, int pos}) _dec(String s, int i) {
    while (i < s.length && s[i] == ' ') {
      i++;
    }
    if (s[i] == '"') {
      final b = StringBuffer();
      i++;
      while (s[i] != '"') {
        if (s[i] == r'\') {
          i++;
          b.write(s[i] == 'n' ? '\n' : s[i]);
        } else {
          b.write(s[i]);
        }
        i++;
      }
      return (value: b.toString(), pos: i + 1);
    }
    if (s[i] == '{') {
      final map = <String, dynamic>{};
      i++;
      while (s[i] != '}') {
        final k = _dec(s, i);
        i = k.pos + 1; // skip ':'
        final v = _dec(s, i);
        map[k.value as String] = v.value;
        i = v.pos;
        if (i < s.length && s[i] == ',') i++;
      }
      return (value: map, pos: i + 1);
    }
    if (s[i] == '[') {
      final list = <dynamic>[];
      i++;
      while (s[i] != ']') {
        final v = _dec(s, i);
        list.add(v.value);
        i = v.pos;
        if (i < s.length && s[i] == ',') i++;
      }
      return (value: list, pos: i + 1);
    }
    final start = i;
    while (i < s.length && !'}], \n'.contains(s[i])) {
      i++;
    }
    final t = s.substring(start, i);
    if (t == 'true') return (value: true, pos: i);
    if (t == 'false') return (value: false, pos: i);
    if (t == 'null') return (value: null, pos: i);
    return (value: num.tryParse(t) ?? t, pos: i);
  }

  static String jsString(String s) => encode(s);
}
