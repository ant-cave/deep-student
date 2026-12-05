// e2e_b8_dashboard.dart — 学习桌面真机 e2e（五路聚合数据源）
// 运行: DS_WEB_TOKEN=... dart run bin/e2e_b8_dashboard.dart [wsUrl]
import 'dart:async';
import 'dart:convert';
import 'dart:io';

Future<void> main(List<String> args) async {
  final wsUrl = args.isNotEmpty ? args[0] : 'ws://127.0.0.1:1428/api/ws';
  final token = Platform.environment['DS_WEB_TOKEN'] ?? '';
  final ws = await WebSocket.connect(token.isEmpty ? wsUrl : '$wsUrl?token=$token');
  var nextId = 0xD000;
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

  final now = DateTime.now();
  final today = '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';

  // ── 逐路数据源可达性（聚合页面同款命令）──
  dynamic studyR, pomoR, reviewR, insightR, sessionR;

  try {
    studyR = await invoke('study_time_range', {'from': today, 'to': today});
    check('study_time_range 返回数组', studyR is List, detail: '$studyR');
    if (studyR is List) {
      check('今日条目 date 格式一致',
          studyR.isEmpty || studyR.any((e) => e is Map && (e['date'] ?? '').toString().startsWith(now.year.toString())),
          detail: '$studyR');
    }
  } catch (e) {
    check('study_time_range 可达', false, detail: '$e');
  }

  try {
    pomoR = await invoke('pomodoro_daily_stats', {'days': 1});
    check('pomodoro_daily_stats 返回数组', pomoR is List, detail: '$pomoR');
  } catch (e) {
    check('pomodoro_daily_stats 可达', false, detail: '$e');
  }

  try {
    reviewR = await invoke('review_plan_get_due', {'examId': null, 'untilDate': null});
    // 实测返回包装对象 {plans:[],total,has_more}——plans 数组为到期队列
    check('review_plan_get_due 返回包装对象含 plans 数组',
        reviewR is Map && (reviewR['plans'] ?? reviewR['items'] ?? reviewR) is List,
        detail: '$reviewR');
  } catch (e) {
    check('review_plan_get_due 可达', false, detail: '$e');
  }

  try {
    insightR = await invoke('insight_list', {'status': 'active', 'limit': 100});
    check('insight_list(active) 返回数组', insightR is List, detail: '$insightR');
  } catch (e) {
    check('insight_list 可达', false, detail: '$e');
  }

  try {
    sessionR = await invoke('chat_v2_list_sessions', {'limit': 20});
    check('chat_v2_list_sessions 返回数组', sessionR is List, detail: '${sessionR.runtimeType}');
  } catch (e) {
    check('chat_v2_list_sessions 可达', false, detail: '$e');
  }

  // ── 聚合语义：至少 3 路成功即算桌面可用（局部失败可接受）──
  final oks = [
    studyR is List, pomoR is List, reviewR is List, insightR is List, sessionR is List
  ].where((b) => b).length;
  check('聚合 >=3/5 路成功（局部失败不阻塞语义）', oks >= 3, detail: 'oks=$oks');

  ws.close();
  print('\n===== dashboard e2e: pass=$pass fail=$fail =====');
  exit(fail == 0 ? 0 : 1);
}
