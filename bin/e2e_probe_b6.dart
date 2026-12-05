/// b6-mindmap E2E probe: real Host generation + edit_nodes + content load.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

final _pending = <int, Completer<dynamic>>{};

void route(ws) {
  ws.listen((data) {
    if (data is! String) return;
    Map m;
    try {
      m = jsonDecode(data) as Map;
    } catch (_) {
      return;
    }
    if (m['type'] == 'result') {
      final cb = m['callbackId'] as int;
      final c = _pending.remove(cb);
      if (c != null && !c.isCompleted) {
        final body = m['body'];
        c.complete(body?['kind'] == 'json' ? jsonDecode(body['data'] as String) : body?['data']);
      }
    } else if (m['type'] == 'emit-js') {
      final ev = m['event'];
      final p = m['payload'];
      Map payload;
      try {
        payload = p is String ? jsonDecode(p) as Map : p as Map;
      } catch (_) {
        return;
      }
      if (ev is String && ev.startsWith('chat_v2_event_')) {
        _onChatEvent(payload);
      }
    }
  });
}

String? versionId;
String? mindmapId;
final toolCalls = <String>[];

void _onChatEvent(Map ev) {
  if (ev['type'] == 'tool_call' && ev['toolName'] is String) {
    final tn = ev['toolName'] as String;
    final key = '$tn/${ev['phase']}';
    if (tn.contains('mindmap') && !toolCalls.contains(key)) {
      toolCalls.add(key);
      print('TOOL: $key');
      if (ev['phase'] == 'end') {
        final r = ev['result'];
        final s = r is String ? r : jsonEncode(r);
        print('TOOL-OUT: ${s.substring(0, 400.clamp(0, s.length))}');
        try {
          dynamic d = jsonDecode(s);
          Map? out;
          if (d is Map && d['toolOutput'] is String) {
            out = jsonDecode(d['toolOutput'] as String) as Map?;
          } else if (d is Map && d['toolOutput'] is Map) {
            out = d['toolOutput'] as Map?;
          } else if (d is Map) {
            out = d;
          }
          final vid = out?['versionId'] ?? out?['version_id'];
          if (vid is String && vid.startsWith('mv_')) versionId = vid;
          final mid = out?['id'] ?? out?['mindmapId'];
          if (mid is String && mid.startsWith('mm_')) mindmapId = mid;
        } catch (_) {}
      }
    }
  }
}

Future<dynamic> invoke(WebSocket ws, String cmd, Object? args) async {
  var cb = DateTime.now().microsecondsSinceEpoch & 0xffffff;
  while (_pending.containsKey(cb)) {
    cb = (cb + 7) & 0xffffff;
  }
  final c = Completer<dynamic>();
  _pending[cb] = c;
  ws.add(jsonEncode({
    'type': 'invoke',
    'cmd': cmd,
    'callback': cb,
    'error': (cb + 1) & 0xffffff | 1,
    'payload': {'contentType': 'application/json', 'data': jsonEncode(args)},
    'headers': <String, String>{},
  }));
  return c.future.timeout(const Duration(seconds: 90));
}

void main(List<String> args) async {
  final token = args[0];
  final topic = args.length > 1 ? args[1] : '数据结构与算法';
  final ws = await WebSocket.connect('ws://127.0.0.1:1428/api/ws?token=$token');
  route(ws);
  print('WS connected');

  final v = await invoke(ws, 'plugin:app|version', {});
  print('version: $v');

  final sessions = await invoke(ws, 'chat_v2_list_sessions', {'limit': 5});
  final list = (sessions as List);
  final sid = list.isNotEmpty ? list[0]['id'] as String : 'default';
  print('use sessionId: $sid (${list.length} sessions)');

  final handlerCb = (DateTime.now().microsecondsSinceEpoch & 0xffffff) + 10;
  final listenRes = await invoke(ws, 'plugin:event|listen',
      {'event': 'chat_v2_event_$sid', 'target': {'kind': 'Any'}, 'handler': handlerCb});
  print('listener: ${jsonEncode(listenRes).substring(0, 120.clamp(0, jsonEncode(listenRes).length))}');

  final prompt = '请用 builtin-mindmap_create 工具为我创建一个关于「$topic」的思维导图：'
      '根节点为 $topic，一级分支 3 个（概念/操作/应用），每个分支 2 个二级节点，'
      '并在回复末尾用 [思维导图:versionId:标题] 格式引用。';
  // 显式加载 mindmap-tools 技能（上游工具目录含 load_skills）
  try {
    final sk = await invoke(ws, 'load_skills', {'names': ['mindmap-tools', 'learning-resource']});
    print('load_skills: ${jsonEncode(sk).substring(0, 150.clamp(0, jsonEncode(sk).length))}');
  } catch (e) {
    print('load_skills failed: $e');
  }
  await invoke(ws, 'chat_v2_send_message', {
    'request': {
      'sessionId': sid,
      'content': prompt,
      'userMessageId': 'u_e2e_${DateTime.now().millisecondsSinceEpoch}',
      'assistantMessageId': 'a_e2e_${DateTime.now().millisecondsSinceEpoch}',
    }
  });
  print('generation prompt sent');

  final deadline = DateTime.now().add(const Duration(seconds: 180));
  while (versionId == null && DateTime.now().isBefore(deadline)) {
    await Future<void>.delayed(const Duration(seconds: 2));
  }
  print('toolCalls: $toolCalls');
  print('versionId=$versionId mindmapId=$mindmapId');

  if (versionId == null) {
    final hist = await invoke(ws, 'chat_v2_load_messages_page', {'sessionId': sid, 'limit': 3});
    final msgs = hist?['messages'] as List?;
    if (msgs != null) {
      for (final m in msgs) {
        final c = m['content'];
        if (c is String && c.contains('[思维导图:')) {
          final match = RegExp(r'\[思维导图:(mv_[A-Za-z0-9]+)(?::([^\]]*))?\]').firstMatch(c);
          if (match != null) versionId = match.group(1);
          print('FALLBACK ref from history');
        }
      }
    }
  }

  if (versionId != null) {
    final content = await invoke(ws, 'resource_read', {'id': versionId});
    final s = jsonEncode(content);
    print('RESOURCE_READ len=${s.length} hasRoot=${s.contains('"root"')}');
    print('SAMPLE: ${s.substring(0, 260.clamp(0, s.length))}');
  }
  if (mindmapId != null) {
    final doc = await invoke(ws, 'resource_read', {'id': mindmapId});
    final ds = jsonEncode(doc);
    // find a real node id from doc
    final m2 = RegExp(r'"id"\s*:\s*"([A-Za-z0-9_\-]+)"').allMatches(ds);
    final ids = m2.map((e) => e.group(1)!).where((i) => i != mindmapId).toList();
    final target = ids.isNotEmpty ? ids.last : 'root';
    print('edit target node: $target (of ${ids.length} ids)');
    final edit = await invoke(ws, 'mindmap_edit_nodes', {
      'mindmap_id': mindmapId,
      'operations': [
        {'type': 'add_node', 'parent_id': target, 'data': {'text': 'E2E新增节点'}},
      ],
    });
    print('edit_nodes: ${jsonEncode(edit).substring(0, 200.clamp(0, jsonEncode(edit).length))}');
    // verify content contains the new node
    final after = await invoke(ws, 'resource_read', {'id': mindmapId});
    print('after edit contains E2E node: ${jsonEncode(after).contains('E2E新增节点')}');
  }
  print('DONE');
}
