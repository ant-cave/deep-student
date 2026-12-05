/// b7-chat E2E probe: chat_v2_search_sessions / search_content / load_messages_page /
/// stage_context_attachments（真实会话真实验证）。
import 'dart:async';
import 'dart:convert';
import 'dart:io';

Future<void> main(List<String> args) async {
  final wsUrl = args.isNotEmpty ? args[0] : 'ws://127.0.0.1:1428/api/ws';
  final ws = await WebSocket.connect(wsUrl);
  final pending = <int, Completer<dynamic>>{};
  var nextId = 0x5000;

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

  // 1 会话列表（搜索空串兜底语义）
  List sessions = const [];
  try {
    final r = await invoke('chat_v2_list_sessions', {'limit': 10});
    sessions = r is List ? r : const [];
    check('chat_v2_list_sessions', true, detail: 'count=${sessions.length}');
  } catch (e) {
    check('chat_v2_list_sessions', false, detail: '$e');
  }

  // 2 会话标题搜索
  try {
    final r = await invoke('chat_v2_search_sessions',
        {'query': '测试', 'limit': 20, 'includeArchived': true});
    check('chat_v2_search_sessions', r is List, detail: 'hits=${r is List ? r.length : 0}');
  } catch (e) {
    check('chat_v2_search_sessions', false, detail: '$e');
  }

  // 3 全文内容搜索
  try {
    final r = await invoke('chat_v2_search_content', {'query': '的', 'limit': 10});
    check('chat_v2_search_content', r is List,
        detail: 'hits=${r is List ? r.length : 0}'
            '${r is List && r.isNotEmpty ? ' first=${jsonEncode(r.first).substring(0, 80.clamp(0, jsonEncode(r.first).length))}' : ''}');
  } catch (e) {
    check('chat_v2_search_content', false, detail: '$e');
  }

  // 4 消息/块加载（取第一个会话）
  if (sessions.isNotEmpty) {
    final sid = (sessions.first as Map)['id'];
    try {
      final r = await invoke('chat_v2_load_messages_page', {'sessionId': sid, 'limit': 5});
      final blocks = r is Map ? (r['blocks'] as List? ?? []) : const [];
      check('chat_v2_load_messages_page', r is Map,
          detail: 'sid=$sid messages=${r is Map ? (r['messages'] as List? ?? []).length : 0} blocks=${blocks.length}');
    } catch (e) {
      check('chat_v2_load_messages_page', false, detail: '$e');
    }
  } else {
    check('chat_v2_load_messages_page', false, skipped: true, detail: 'no sessions');
  }

  // 5 附件暂存（写操作：用 vfs 里已有的 PDF 资源做一次真实暂存，随后无需清理——附件为会话上下文引用）
  String? pdfPath;
  String? pdfSourceId;
  try {
    final r = await invoke('dstu_list', {'path': '/'});
    final nodes = r is List ? r : (r is Map ? (r['nodes'] ?? []) : const []);
    for (final n in (nodes as List)) {
      if (n is Map && '${n['previewType'] ?? ''}' == 'pdf') {
        pdfPath = n['path'] as String?;
        pdfSourceId = (n['sourceId'] ?? n['id']) as String?;
        break;
      }
    }
  } catch (_) {}
  if (sessions.isNotEmpty && pdfPath != null && pdfSourceId != null) {
    final sid = (sessions.first as Map)['id'];
    try {
      final r = await invoke('chat_v2_stage_context_attachments', {
        'sessionId': sid,
        'items': [
          {'resourceId': pdfPath, 'sourceId': pdfSourceId, 'displayName': 'e2e附件.pdf'},
        ],
      });
      final ok = r is Map && (r['observedItems'] ?? 0) >= 1;
      check('chat_v2_stage_context_attachments', ok,
          detail: 'expected=${r is Map ? r['expectedItems'] : '-'} observed=${r is Map ? r['observedItems'] : '-'}');
    } catch (e) {
      check('chat_v2_stage_context_attachments', false, detail: '$e');
    }
  } else {
    check('chat_v2_stage_context_attachments', false,
        skipped: true, detail: 'no session or no pdf resource');
  }

  await ws.close();
  print('---');
  print('E2E RESULT: pass=$pass fail=$fail skip=$skip');
  exit(fail > 0 ? 1 : 0);
}
