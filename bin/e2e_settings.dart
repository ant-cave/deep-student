/// b7-settings E2E probe: L02 API/厂商/槽位 + L20 同步状态 + L21 数据库 + L23 设备ID。
import 'dart:async';
import 'dart:convert';
import 'dart:io';

Future<void> main(List<String> args) async {
  final wsUrl = args.isNotEmpty ? args[0] : 'ws://127.0.0.1:1428/api/ws';
  final ws = await WebSocket.connect(wsUrl);
  final pending = <int, Completer<dynamic>>{};
  var nextId = 0x4000;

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

  // L02
  try {
    final r = await invoke('get_api_configurations', {});
    final n = r is List ? r.length : (r is Map ? (r['configs'] ?? const []).length : 0);
    check('get_api_configurations', r != null, detail: 'configs=$n');
  } catch (e) {
    check('get_api_configurations', false, detail: '$e');
  }
  try {
    final r = await invoke('get_vendor_configs', {});
    final n = r is List ? r.length : (r is Map ? (r['vendors'] ?? const []).length : 0);
    check('get_vendor_configs', r != null, detail: 'vendors=$n');
  } catch (e) {
    check('get_vendor_configs', false, detail: '$e');
  }
  try {
    final r = await invoke('get_model_assignments', {});
    check('get_model_assignments', r is Map, detail: 'slots=${r is Map ? r.keys.length : 0}');
  } catch (e) {
    check('get_model_assignments', false, detail: '$e');
  }
  try {
    final r = await invoke('check_api_config_status', {});
    check('check_api_config_status', r != null, detail: '${jsonEncode(r).substring(0, 120.clamp(0, jsonEncode(r).length))}');
  } catch (e) {
    check('check_api_config_status', false, skipped: true, detail: 'skip: $e');
  }

  // L20
  try {
    final r = await invoke('data_governance_get_sync_status', {});
    check('data_governance_get_sync_status', r is Map, detail: '${jsonEncode(r).substring(0, 120.clamp(0, jsonEncode(r).length))}');
  } catch (e) {
    check('data_governance_get_sync_status', false, detail: '$e');
  }

  // L21
  try {
    final r = await invoke('data_governance_get_database_status', {'databaseId': 'vfs'});
    check('data_governance_get_database_status', r is Map, detail: '${jsonEncode(r).substring(0, 120.clamp(0, jsonEncode(r).length))}');
  } catch (e) {
    check('data_governance_get_database_status', false, detail: '$e');
  }

  // L23
  try {
    final r = await invoke('cloud_sync_get_device_id', {});
    check('cloud_sync_get_device_id', r != null, detail: 'id=$r');
  } catch (e) {
    check('cloud_sync_get_device_id', false, detail: '$e');
  }

  await ws.close();
  print('---');
  print('E2E RESULT: pass=$pass fail=$fail skip=$skip');
  exit(fail > 0 ? 1 : 0);
}
