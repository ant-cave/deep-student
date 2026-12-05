/// b7-learning-today E2E probe: fsrs_get_stats / review_plan_get_stats / review_plan_get_due /
/// qbank_get_question / study_time_range / fsrs_get_review_statistics / pomodoro_daily_stats
import 'dart:async';
import 'dart:convert';
import 'dart:io';

Future<void> main(List<String> args) async {
  final wsUrl = args.isNotEmpty
      ? args[0]
      : 'ws://127.0.0.1:1428/api/ws';
  final ws = await WebSocket.connect(wsUrl);
  final pending = <int, Completer<dynamic>>{};
  var nextId = 0x2000;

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
      final other = m["otherId"] as int?;
      if (pending.containsKey(cb)) {
        final c = pending.remove(cb);
        if (c != null && !c.isCompleted) c.complete(val);
      } else if (other != null && pending.containsKey(other)) {
        // error routing: callbackId = requested error id, otherId = requested callback id
        final ec = pending.remove(other);
        if (ec != null && !ec.isCompleted) {
          ec.completeError(val is String ? val : (val?.toString() ?? "host error"));
        }
      }
    }
  });

  Future<dynamic> invoke(String cmd, Object? args) {
    final cb = nextId++;
    final err = nextId++;
    final comp = Completer<dynamic>();
    pending[cb] = comp;
    final frame = jsonEncode({
      'type': 'invoke', 'cmd': cmd, 'callback': cb, 'error': err,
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

  try {
    final s = await invoke('fsrs_get_stats', {});
    check('fsrs_get_stats', s is Map, detail: 'due=${s['due']} total=${s['total']}');
  } catch (e) {
    check('fsrs_get_stats', false, detail: '$e');
  }

  try {
    final s = await invoke('review_plan_get_stats', {'examId': null});
    check('review_plan_get_stats', s is Map,
        detail: 'due_today=${s['due_today']} total_plans=${s['total_plans']}');
  } catch (e) {
    check('review_plan_get_stats', false, detail: '$e');
  }

  List plans = const [];
  try {
    final d = await invoke('review_plan_get_due', {'examId': null, 'untilDate': null});
    plans = d is Map ? (d['plans'] as List? ?? []) : const [];
    check('review_plan_get_due', d is Map, detail: 'plans=${plans.length}');
  } catch (e) {
    check('review_plan_get_due', false, detail: '$e');
  }

  if (plans.isNotEmpty) {
    final qid = plans.first['question_id'];
    try {
      final q = await invoke('qbank_get_question', {'questionId': qid});
      check('qbank_get_question', q is Map, detail: 'id=$qid');
    } catch (e) {
      check('qbank_get_question', false, detail: '$e');
    }
  } else {
    check('qbank_get_question', false, skipped: true, detail: 'no due plans');
  }

  try {
    final r = await invoke('study_time_range', {'from': '2026-11-29', 'to': '2026-12-05'});
    check('study_time_range', r is List, detail: 'days=${(r as List).length}');
  } catch (e) {
    check('study_time_range', false, detail: '$e');
  }

  try {
    final r = await invoke('fsrs_get_review_statistics', {'days': 7});
    final daily = r is Map ? (r['dailyReviews'] as List? ?? []) : const [];
    check('fsrs_get_review_statistics', r is Map,
        detail: 'dailyReviews=${daily.length}');
  } catch (e) {
    check('fsrs_get_review_statistics', false, detail: '$e');
  }

  try {
    final r = await invoke('pomodoro_daily_stats', {'days': 7});
    check('pomodoro_daily_stats', r is List, detail: 'days=${(r as List).length}');
  } catch (e) {
    check('pomodoro_daily_stats', false, detail: '$e');
  }

  await ws.close();
  print('---');
  print('E2E RESULT: pass=$pass fail=$fail skip=$skip');
  exit(fail > 0 ? 1 : 0);
}
