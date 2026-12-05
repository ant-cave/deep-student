// e2e_b8_plugin.dart — 插件工坊真机 e2e（F1-kernel plugin_*）
// 运行: DS_WEB_TOKEN=... dart run bin/e2e_b8_plugin.dart [wsUrl]
import 'dart:async';
import 'dart:convert';
import 'dart:io';

Future<void> main(List<String> args) async {
  final wsUrl = args.isNotEmpty ? args[0] : 'ws://127.0.0.1:1428/api/ws';
  final token = Platform.environment['DS_WEB_TOKEN'] ?? '';
  final ws = await WebSocket.connect(token.isEmpty ? wsUrl : '$wsUrl?token=$token');
  var nextId = 0xB000;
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

  // ── 1. plugin_list ──
  final list = await invoke('plugin_list', {});
  check('plugin_list 返回数组', list is List, detail: '${list.runtimeType}');
  if (list is! List || list.isEmpty) {
    print('NOTE  插件列表为空，跳过后续状态/启停断言');
    ws.close();
    print('\n===== plugin e2e: pass=$pass fail=$fail =====');
    exit(fail == 0 ? 0 : 1);
  }

  // ── 2. PluginInfo 结构（$defs required 字段）──
  final first = list.first as Map;
  check('PluginInfo 含 required 字段',
      first.containsKey('id') &&
          first.containsKey('label') &&
          first.containsKey('kind') &&
          first.containsKey('state') &&
          first.containsKey('enabled') &&
          first.containsKey('configured') &&
          first.containsKey('bound'),
      detail: '$first');
  final pid = first['id'] as String;
  final wasEnabled = first['enabled'] == true;

  // ── 3. plugin_get_status ──
  final status = await invoke('plugin_get_status', {'id': pid});
  check('plugin_get_status 返回 snapshot',
      status is Map && status.containsKey('state'), detail: '$status');

  // ── 4. plugin_get_config（只读）──
  final cfg = await invoke('plugin_get_config', {'id': pid});
  check('plugin_get_config 可达', true, detail: '${cfg.runtimeType}');

  // ── 5. plugin_set_enabled 启停往返（真实写，恢复现场）──
  try {
    await invoke('plugin_set_enabled', {'id': pid, 'enabled': !wasEnabled});
    final list2 = await invoke('plugin_list', {});
    final found = (list2 as List).any((e) =>
        e is Map && e['id'] == pid && (e['enabled'] == true) == !wasEnabled);
    check('plugin_set_enabled 翻转生效', found, detail: '$list2');
    // 恢复
    await invoke('plugin_set_enabled', {'id': pid, 'enabled': wasEnabled});
    final list3 = await invoke('plugin_list', {});
    final restored = (list3 as List).any((e) =>
        e is Map && e['id'] == pid && (e['enabled'] == true) == wasEnabled);
    check('启停后恢复现场', restored, detail: '$list3');
  } catch (e) {
    check('plugin_set_enabled 往返', false, detail: '$e');
  }

  ws.close();
  print('\n===== plugin e2e: pass=$pass fail=$fail =====');
  exit(fail == 0 ? 0 : 1);
}
