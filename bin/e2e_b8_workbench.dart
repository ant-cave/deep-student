// e2e_b8_workbench.dart — 工作台真机 e2e（L04 chat_v2_list_sessions + workspace_*）
// 运行: DS_WEB_TOKEN=... dart run bin/e2e_b8_workbench.dart [wsUrl]
import 'dart:async';
import 'dart:convert';
import 'dart:io';

Future<void> main(List<String> args) async {
  final wsUrl = args.isNotEmpty ? args[0] : 'ws://127.0.0.1:1428/api/ws';
  final token = Platform.environment['DS_WEB_TOKEN'] ?? '';
  final ws = await WebSocket.connect(token.isEmpty ? wsUrl : '$wsUrl?token=$token');
  var nextId = 0xC000;
  final pending = <int, Completer<dynamic>>{};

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
        pending.remove(cb)?.complete(val);
      } else if (other != null && pending.containsKey(other)) {
        pending.remove(other)?.completeError(val is String ? val : '${val ?? 'host error'}');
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
    return comp.future.timeout(const Duration(seconds: 15), onTimeout: () {
      pending.remove(cb);
      throw TimeoutException('invoke $cmd');
    });
  }

  var pass = 0, fail = 0;
  void check(String name, bool ok, {String detail = ''}) {
    if (ok) {
      pass++;
      print('PASS  $name');
    } else {
      fail++;
      print('FAIL  $name  $detail');
    }
  }

  // ── 1. 会话列表 ──
  final sessions = await invoke('chat_v2_list_sessions', {'limit': 10});
  check('chat_v2_list_sessions 返回数组', sessions is List,
      detail: '${sessions.runtimeType}');
  if (sessions is! List || sessions.isEmpty) {
    print('NOTE  无会话，尝试创建一个');
    final created = await invoke('chat_v2_create_session', {'mode': 'chat'});
    final sid = created is Map ? (created['id'] ?? created['session']?['id']) : null;
    if (sid is String) {
      print('NOTE  已创建临时会话 $sid（留作工作区 e2e 用）');
    }
  }
  final sessList = sessions is List ? sessions : <dynamic>[];
  final sid0 = sessList.isNotEmpty && sessList.first is Map
      ? (sessList.first as Map)['id'] as String?
      : null;
  if (sid0 == null || sid0.isEmpty) {
    print('NOTE  无法取得会话 id，workspace 链路标记 SKIP');
    ws.close();
    print('\n===== workbench e2e: pass=$pass fail=$fail =====');
    exit(fail == 0 ? 0 : 1);
  }

  // ── 2. workspace_list_all ──
  final workspaces = await invoke('workspace_list_all', {'sessionId': sid0});
  check('workspace_list_all 返回数组', workspaces is List,
      detail: '${workspaces.runtimeType}');
  final wsList = workspaces is List ? workspaces : <dynamic>[];
  if (wsList.isEmpty) {
    // 尝试创建工作区（真实写；e2e 结束不删除会话级产物影响极小，但报告说明）
    try {
      final created = await invoke('workspace_create',
          {'sessionId': sid0, 'request': {'name': 'B8-E2E 工作区'}});
      print('NOTE  workspace_create: $created');
      final ws2 = await invoke('workspace_list_all', {'sessionId': sid0});
      check('workspace_create 后列表非空', ws2 is List && (ws2 as List).isNotEmpty,
          detail: '$ws2');
    } catch (e) {
      check('workspace_create 可达', false, detail: '$e');
    }
  }
  final finalList = wsList.isNotEmpty
      ? wsList
      : ((await invoke('workspace_list_all', {'sessionId': sid0})) as List? ?? []);
  if (finalList.isEmpty) {
    print('NOTE  该会话无工作区且创建失败，后续文档链路 SKIP');
    ws.close();
    print('\n===== workbench e2e: pass=$pass fail=$fail =====');
    exit(fail == 0 ? 0 : 1);
  }

  final wid = (finalList.first as Map)['id'] as String;

  // ── 3. workspace_get ──
  final got = await invoke('workspace_get', {'sessionId': sid0, 'workspaceId': wid});
  check('workspace_get 读回一致', got is Map && got['id'] == wid, detail: '$got');

  // ── 4. workspace_list_documents ──
  final docs = await invoke('workspace_list_documents',
      {'sessionId': sid0, 'workspaceId': wid});
  check('workspace_list_documents 返回数组', docs is List, detail: '${docs.runtimeType}');
  final docList = docs is List ? docs : <dynamic>[];
  if (docList.isEmpty) {
    try {
      final created = await invoke('workspace_create_document',
          {'sessionId': sid0, 'workspaceId': wid,
           'request': {'doc_type': 'md', 'title': 'B8-E2E 临时文档', 'content': '# e2e\n内容'}});
      print('NOTE  workspace_create_document: $created');
    } catch (e) {
      print('NOTE  workspace_create_document 失败: $e');
    }
  }
  final docList2 = docList.isNotEmpty
      ? docList
      : ((await invoke('workspace_list_documents',
              {'sessionId': sid0, 'workspaceId': wid})) as List? ?? []);

  // ── 5. workspace_get_document ──
  if (docList2.isNotEmpty) {
    final did = (docList2.first as Map)['id'] as String;
    final content = await invoke('workspace_get_document',
        {'sessionId': sid0, 'workspaceId': wid, 'documentId': did});
    check('workspace_get_document 返回 string|null',
        content == null || content is String, detail: '${content.runtimeType}');
    final info = docList2.first as Map;
    check('DocumentInfo 结构完整',
        info.containsKey('doc_type') && info.containsKey('title') &&
            info.containsKey('version') && info.containsKey('updated_at'),
        detail: '$info');
  } else {
    print('SKIP  workspace_get_document（无文档）');
  }

  ws.close();
  print('\n===== workbench e2e: pass=$pass fail=$fail =====');
  exit(fail == 0 ? 0 : 1);
}
