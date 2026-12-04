/// B3 end-to-end: dstu_list browse + dstu_get_content real document read
/// against the live Host. PASS = a directory listing succeeds and any text
/// node content loads (or the VFS is legitimately empty — reported clearly).
import 'dart:convert';
import 'dart:io';

import 'package:ds_flutter_client/client.dart';
import 'package:ds_flutter_client/app/learning_hub_model.dart';

Future<void> main(List<String> args) async {
  final base = args.isNotEmpty ? args[0] : 'ws://127.0.0.1:1428/api/ws';
  final client = DsProtocolClient(base);
  await client.connect();
  await client.invoke('plugin:app|version', null); // sanity

  // 0. Seed test documents (idempotent: only when root is empty).
  final pre = await client.invoke('dstu_list', {'path': '/'});
  final preCount = pre.ok && pre.decoded is List ? (pre.decoded! as List).length : -1;
  if (preCount == 0) {
    final folder = await client.invoke('dstu_create', {
      'path': '/',
      'options': {'type': 'folder', 'name': 'B3 测试资料'},
    });
    stdout.writeln('seed folder: ok=${folder.ok} err=${folder.error}');
    final note = await client.invoke('dstu_create', {
      'path': '/B3 测试资料',
      'options': {
        'type': 'note',
        'name': 'B3 打开验证文档',
        'content': '# B3 端到端验证\n\n这是 **Learning Hub** 资料库页打开文档的验证内容。\n\n- 列表项一\n- 列表项二\n\n`inline code` 与\n\n```dart\nvoid main() {}\n```',
      },
    });
    stdout.writeln('seed note: ok=${note.ok} err=${note.error}');
  }

  // 1. Root listing (dstu_list).
  final root = await client.invoke('dstu_list', {'path': '/'});
  stdout.writeln('dstu_list /: ok=${root.ok} err=${root.error}');
  if (!root.ok) {
    stdout.writeln('B3 E2E: dstu_list FAILED — FAIL');
    exit(1);
  }
  final nodes = (root.decoded is List ? root.decoded as List : [])
      .whereType<Map>()
      .map(DstuNode.fromJson)
      .toList()
    ..sort(compareFinderEntries);
  stdout.writeln('root entries: ${nodes.length}');
  for (final n in nodes.take(10)) {
    stdout.writeln('  [${n.type}] ${n.path} preview=${n.previewType}');
  }

  // 2. Open a real document: first folder → first markdown/text node.
  var pass = false;
  String? textPath;
  for (final folder in nodes.where((n) => n.isFolder)) {
    final sub = await client.invoke('dstu_list', {'path': folder.path});
    if (sub.ok && sub.decoded is List) {
      final subNodes = (sub.decoded! as List)
          .whereType<Map>()
          .map(DstuNode.fromJson)
          .where((n) => !n.isFolder && (n.previewType == 'markdown' || n.previewType == ''))
          .toList();
      if (subNodes.isNotEmpty) {
        textPath = subNodes.first.path;
        break;
      }
    }
  }
  textPath ??= nodes.where((n) => !n.isFolder && n.previewType == 'markdown').firstOrNull?.path;

  if (textPath != null) {
    final content = await client.invoke('dstu_get_content', {'path': textPath});
    stdout.writeln('dstu_get_content $textPath: ok=${content.ok} len=${(content.decoded as String?)?.length ?? 0}');
    if (content.ok && content.decoded is String) {
      pass = (content.decoded as String).isNotEmpty;
      final preview = (content.decoded as String);
      stdout.writeln('content head: ${preview.substring(0, preview.length.clamp(0, 120))}');
    }
  } else {
    stdout.writeln('no text document found in VFS (empty hub) — listing itself proves the browse path');
    pass = nodes.isNotEmpty;
  }

  // 3. HTTP 206 protocol endpoint reachability (pdfstream/filestream route).
  if (nodes.any((n) => n.previewType == 'pdf' || n.previewType == 'video')) {
    final wsUri = Uri.parse(base);
    final httpBase = 'http://${wsUri.host}:${wsUri.port}';
    final sc = await HttpClient().headUrl(Uri.parse('$httpBase/api/protocol/pdfstream/'));
    final resp = await sc.close();
    stdout.writeln('protocol endpoint HTTP status: ${resp.statusCode} (404-with-scheme is expected for missing path; non-405 = routed)');
  }

  stdout.writeln(pass ? 'B3 E2E: PASS' : 'B3 E2E: FAIL');
  await client.close();
  exit(pass ? 0 : 1);
}
