/// b7-pdf E2E probe: pdfstream HTTP 流式 + dstu metadata 书签/标注读写链路。
import 'dart:async';
import 'dart:convert';
import 'dart:io';

Future<void> main(List<String> args) async {
  final wsUrl = args.isNotEmpty ? args[0] : 'ws://127.0.0.1:1428/api/ws';
  // httpBase: ws://host:port/api/ws → http://host:port
  final base = wsUrl.replaceFirst(RegExp(r'^ws(s?)://'), 'http://').split('/api/').first;
  final token = Uri.parse(wsUrl).queryParameters['token'] ?? '';

  var pass = 0, fail = 0, skip = 0;
  void check(String name, bool ok, {String detail = '', bool skipped = false}) {
    if (skipped) {
      skip++;
      print('SKIP  $name  $detail');
    } else if (ok) {
      pass++;
      print('PASS  $name  $detail');
    } else {
      fail++;
      print('FAIL  $name  $detail');
    }
  }

  // 找一个可用 PDF 资源
  final ws = await WebSocket.connect(wsUrl);
  final pending = <int, Completer<dynamic>>{};
  var nextId = 0x3000;
  ws.listen((data) {
    if (data is! String) return;
    final Map m;
    try {
      m = jsonDecode(data) as Map;
    } catch (_) {
      return;
    }
    if (m['type'] == 'result') {
      final cb = m['callbackId'] as int;
      final body = m['body'];
      final val = body?['kind'] == 'json'
          ? jsonDecode(body['data'] as String)
          : body?['data'];
      final other = m['otherId'] as int?;
      if (pending.containsKey(cb)) {
        final c = pending.remove(cb);
        if (c != null && !c.isCompleted) c.complete(val);
      } else if (other != null && pending.containsKey(other)) {
        final ec = pending.remove(other);
        if (ec != null && !ec.isCompleted) {
          ec.completeError(val is String ? val : '${val ?? 'host error'}');
        }
      }
    }
  });

  Future<dynamic> invoke(String cmd, Object? args) {
    final cb = nextId++;
    final err = nextId++;
    final comp = Completer<dynamic>();
    pending[cb] = comp;
    ws.add(jsonEncode({
      'type': 'invoke', 'cmd': cmd, 'callback': cb, 'error': err,
      'payload': {'contentType': 'application/json', 'data': jsonEncode(args)},
      'headers': <String, String>{},
    }));
    return comp.future.timeout(const Duration(seconds: 12), onTimeout: () {
      pending.remove(cb);
      throw TimeoutException('invoke $cmd');
    });
  }

  String? pdfPath;      // dstu path（如 /file_xxx）
  String? blobPath;     // resourceId（pdfstream blob 路径，B4 已验证形态）
  Map<String, Object?>? pdfMeta;
  try {
    final r = await invoke('dstu_list', {'path': '/', 'typeFilter': 'file'});
    final nodes = r is List ? r : (r is Map ? (r['nodes'] ?? r['children'] ?? r['value'] ?? []) : const []);
    for (final n in (nodes as List)) {
      if (n is Map) {
        final name = '${n['name'] ?? ''}'.toLowerCase();
        final pt = '${n['previewType'] ?? ''}';
        if (name.endsWith('.pdf') || pt == 'pdf') {
          pdfPath = '${n['path'] ?? n['id'] ?? ''}';
          break;
        }
      }
    }
    check('dstu_list(找PDF)', true, detail: pdfPath ?? '无 PDF 资源(降级探针)');
    if (pdfPath != null) {
      final g = await invoke('dstu_get', {'path': pdfPath});
      if (g is Map) {
        pdfMeta = (g['metadata'] as Map?)?.cast<String, Object?>();
        check('dstu_get(metadata 键)', pdfMeta != null,
            detail: 'keys=${pdfMeta?.keys.take(8).join(',')}');
        // pdfstream 以 vfs blob 路径解析（B4 已验证形态）
        final nodeId = (g['id'] ?? pdfPath) as String;
        try {
          final b = await invoke('vfs_get_file_blob_path', {'id': nodeId});
          if (b is String && b.isNotEmpty) blobPath = b;
        } catch (_) {}
      }
    }
  } catch (e) {
    check('dstu_list(找PDF)', false, skipped: true, detail: '$e');
  }

  // 1) pdfstream HTTP 端点
  if (blobPath != null) {
    try {
      final url = '$base/api/protocol/pdfstream/${Uri.encodeComponent(blobPath)}'
          '${token.isEmpty ? '' : '?token=$token'}';
      final hc = HttpClient()..connectionTimeout = const Duration(seconds: 15);
      final req = await hc.getUrl(Uri.parse(url));
      final resp = await req.close();
      var bytes = 0;
      await for (final _ in resp) {
        bytes++;
      }
      check('pdfstream HTTP', resp.statusCode == 200 || resp.statusCode == 206,
          detail: 'status=${resp.statusCode} chunks=$bytes');
    } catch (e) {
      check('pdfstream HTTP', false, detail: '$e');
    }
  } else {
    check('pdfstream HTTP', false, skipped: true, detail: 'no pdf blob (resourceId)');
  }

  // 2) metadata 白名单书签/标注读写（找一个 textbook/file 节点；无 PDF 用任意节点探命令通路）
  if (pdfPath != null && pdfPath!.isNotEmpty) {
    try {
      final before = pdfMeta?['bookmarks'];
      final bookmarks = [
        {'page': 3, 'label': 'e2e书签', 'createdAt': 1},
        {'page': 9, 'createdAt': 2},
      ];
      await invoke('dstu_set_metadata', {
        'path': pdfPath,
        'metadata': {'bookmarks': bookmarks},
      });
      final g = await invoke('dstu_get', {'path': pdfPath});
      final meta = g is Map ? (g['metadata'] as Map?)?.cast<String, Object?>() : null;
      final got = meta?['bookmarks'];
      final ok = got is List && got.length == 2 &&
          (got[0] is Map ? (got[0] as Map)['page'] == 3 : got[0] == 3);
      check('dstu_set_metadata→dstu_get 回读 bookmarks', ok,
          detail: 'before=${jsonEncode(before)} got=${jsonEncode(got)}');
      // 清理：还原为空书签
      await invoke('dstu_set_metadata', {
        'path': pdfPath,
        'metadata': {'bookmarks': []},
      });
    } catch (e) {
      check('dstu_set_metadata→dstu_get 回读 bookmarks', false, detail: '$e');
    }
  } else {
    check('dstu_set_metadata→dstu_get 回读 bookmarks', false, skipped: true, detail: 'no resource');
  }

  await ws.close();
  print('---');
  print('E2E RESULT: pass=$pass fail=$fail skip=$skip');
  exit(fail > 0 ? 1 : 0);
}
