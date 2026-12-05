/// B9 方案A：本地内核资产 HTTP 托管。
///
/// spike 结论（~/ds_spike/FEASIBILITY.md）：file:// 直开 dist 白屏（相对路径报错 +
/// 启动超时 BLANK_SCREEN），必须经 HTTP 托管。这里用纯 dart:io HttpServer
///（无第三方依赖）把打进 APK assets 的上游 mobile/dist 托管在 127.0.0.1 随机端口。
library;

import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart' show rootBundle;

/// 资产根路径（pubspec.yaml 中打包的上游 dist 目录）。
const String kDsDistAssetRoot = 'assets/dist';

/// 本地资产 HTTP 服务。
class AssetServeServer {
  HttpServer? _server;
  int? _port;
  bool _running = false;

  /// 实际监听端口；未启动时为 null。
  int? get port => _port;

  bool get running => _running;

  String get baseUrl => _port == null ? '' : 'http://127.0.0.1:$_port';

  /// 启动服务（绑定 127.0.0.1，端口由系统分配避免冲突）。
  Future<void> start() async {
    if (_running) return;
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    _server = server;
    _port = server.port;
    _running = true;
    server.listen(_handle, onError: (_) {});
  }

  Future<void> stop() async {
    _running = false;
    final s = _server;
    _server = null;
    _port = null;
    await s?.close(force: true);
  }

  Future<void> _handle(HttpRequest req) async {
    try {
      final path = req.uri.path;
      final assetPath = '$kDsDistAssetRoot$path';
      // 目录请求 → index.html（dist 是 SPA，根路径必须回 index.html）。
      final candidate =
          path.endsWith('/') || path.isEmpty ? '$kDsDistAssetRoot/index.html' : assetPath;
      try {
        final data = await rootBundle.load(candidate);
        final bytes = data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
        req.response.headers.set('Content-Type', _contentType(candidate));
        req.response.headers.set('Access-Control-Allow-Origin', '*');
        req.response.headers.set('Cross-Origin-Opener-Policy', 'same-origin');
        req.response.headers.set('Cross-Origin-Embedder-Policy', 'require-corp');
        req.response.add(bytes);
        await req.response.close();
      } on Exception {
        // SPA fallback：非文件路径回 index.html，静态资源确实缺失才 404。
        final hasExt = candidate.split('/').last.contains('.');
        if (!hasExt) {
          final data = await rootBundle.load('$kDsDistAssetRoot/index.html');
          final bytes = data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
          req.response.headers.set('Content-Type', 'text/html; charset=utf-8');
          req.response.add(bytes);
          await req.response.close();
        } else {
          req.response.statusCode = 404;
          await req.response.close();
        }
      }
    } catch (_) {
      try {
        req.response.statusCode = 500;
        await req.response.close();
      } catch (_) {}
    }
  }
}

/// 扩展名 → MIME。wasm/woff2 等必须正确，否则 WebView 拒绝加载。
String _contentType(String path) {
  final ext = path.substring(path.lastIndexOf('.') + 1).toLowerCase();
  const map = <String, String>{
    'html': 'text/html; charset=utf-8',
    'js': 'application/javascript',
    'mjs': 'application/javascript',
    'css': 'text/css; charset=utf-8',
    'json': 'application/json',
    'wasm': 'application/wasm',
    'png': 'image/png',
    'jpg': 'image/jpeg',
    'jpeg': 'image/jpeg',
    'gif': 'image/gif',
    'svg': 'image/svg+xml',
    'webp': 'image/webp',
    'ico': 'image/x-icon',
    'woff': 'font/woff',
    'woff2': 'font/woff2',
    'ttf': 'font/ttf',
    'otf': 'font/otf',
    'map': 'application/json',
    'txt': 'text/plain; charset=utf-8',
  };
  return map[ext] ?? 'application/octet-stream';
}
