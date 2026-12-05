/// b7-pomodoro E2E probe: 真机 Host 验证 pomodoro_* 命令链。
/// 用法: dart run bin/e2e_pomodoro.dart [wsUrl]
/// 步骤:
///  1) plugin:app|version 连通性
///  2) pomodoro_today_stats（只读）
///  3) pomodoro_list_today（只读）
///  4) pomodoro_daily_stats {days:7}（只读）
///  5) pomodoro_create_record 写入 → pomodoro_get_record → pomodoro_delete_record
///  6) mobile_set_pomodoro_alarm {deadline:0}（可能不支持 → 记录降级）
///  7) pomodoro_stats_overview（可选，失败标 SKIP）
import 'dart:async';
import 'dart:convert';
import 'dart:io';

Future<void> main(List<String> args) async {
  final wsUrl = args.isNotEmpty
      ? args[0]
      : 'ws://127.0.0.1:1428/api/ws';
  final ws = await WebSocket.connect(wsUrl);
  final pending = <int, Completer<dynamic>>{};
  final errors = <int, Completer<dynamic>>{};
  var nextId = 0x1000;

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
      final val =
          body?['kind'] == 'json' ? jsonDecode(body['data'] as String) : body?['data'];
      if (cb == (m['otherId'] as int?)) return; // error routing edge
      final c = pending.remove(cb);
      if (c != null && !c.isCompleted) c.complete(val);
      final e = errors.remove(cb);
      if (e != null && !e.isCompleted) e.complete(val is Map && val['message'] != null
          ? val['message']
          : (val?.toString() ?? 'error'));
    }
  });

  Future<dynamic> invoke(String cmd, Object? args) {
    final cb = nextId++;
    final err = nextId++;
    final comp = Completer<dynamic>();
    final errComp = Completer<dynamic>();
    pending[cb] = comp;
    errors[err] = errComp;
    final frame = jsonEncode({
      'type': 'invoke',
      'cmd': cmd,
      'callback': cb,
      'error': err,
      'payload': {'contentType': 'application/json', 'data': jsonEncode(args)},
      'headers': <String, String>{},
    });
    ws.add(frame);
    return comp.future.timeout(const Duration(seconds: 10), onTimeout: () {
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

  // 1 连通性
  final ver = await invoke('plugin:app|version', {});
  check('app.version', ver != null, detail: 'ver=$ver');

  // 2 today_stats
  try {
    final t = await invoke('pomodoro_today_stats', {});
    check('pomodoro_today_stats', t is Map,
        detail: 'completed=${t['completedCount']} focus=${t['totalFocusSeconds']}');
  } catch (e) {
    check('pomodoro_today_stats', false, detail: '$e');
  }

  // 3 list_today
  try {
    final l = await invoke('pomodoro_list_today', {});
    check('pomodoro_list_today', l is List, detail: 'count=${(l as List).length}');
  } catch (e) {
    check('pomodoro_list_today', false, detail: '$e');
  }

  // 4 daily_stats
  try {
    final d = await invoke('pomodoro_daily_stats', {'days': 7});
    check('pomodoro_daily_stats', d is List,
        detail: 'days=${(d as List).length} first=${d.isNotEmpty ? d.first['date'] : '-'}');
  } catch (e) {
    check('pomodoro_daily_stats', false, detail: '$e');
  }

  // 5 写读删链路
  String? rid;
  try {
    final now = DateTime.now();
    final created = await invoke('pomodoro_create_record', {
      'input': {
        'startTime': now.toIso8601String(),
        'endTime': now.toIso8601String(),
        'duration': 60,
        'actualDuration': 60,
        'type': 'work',
        'status': 'completed',
      }
    });
    rid = created is Map ? created['id'] as String? : null;
    check('pomodoro_create_record', rid != null, detail: 'id=$rid');
  } catch (e) {
    check('pomodoro_create_record', false, detail: '$e');
  }
  if (rid != null) {
    try {
      final got = await invoke('pomodoro_get_record', {'recordId': rid});
      check('pomodoro_get_record', got is Map && got['id'] == rid,
          detail: 'type=${got is Map ? got['type'] : '-'}');
    } catch (e) {
      check('pomodoro_get_record', false, detail: '$e');
    }
    try {
      await invoke('pomodoro_delete_record', {'recordId': rid});
      final gone = await invoke('pomodoro_get_record', {'recordId': rid});
      check('pomodoro_delete_record+get', gone == null,
          detail: 'after-delete=${gone == null ? 'null' : 'still-there'}');
    } catch (e) {
      check('pomodoro_delete_record+get', false, detail: '$e');
    }
  }

  // 6 闹钟（可能不支持）
  try {
    await invoke('mobile_set_pomodoro_alarm', {'deadline': 0});
    check('mobile_set_pomodoro_alarm(取消)', true, detail: 'host accepts');
  } catch (e) {
    check('mobile_set_pomodoro_alarm', false,
        detail: 'unsupported → 前台 Timer 降级: $e');
  }

  // 7 stats_overview（可选）
  try {
    final ov = await invoke('pomodoro_stats_overview', {});
    check('pomodoro_stats_overview', ov is Map,
        detail: 'streak=${ov is Map ? jsonEncode(ov['streak']) : '-'}');
  } catch (e) {
    check('pomodoro_stats_overview', false, skipped: true, detail: 'skip: $e');
  }

  await ws.close();
  print('---');
  print('E2E RESULT: pass=$pass fail=$fail skip=$skip');
  exit(fail > 0 ? 1 : 0);
}
