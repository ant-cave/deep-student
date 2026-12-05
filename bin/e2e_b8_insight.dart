// e2e_b8_insight.dart — 洞察卡片 CRUD 真机 e2e
// 运行: DS_WEB_TOKEN=... dart run bin/e2e_b8_insight.dart [wsUrl]
import 'dart:async';
import 'dart:convert';
import 'dart:io';

Future<void> main(List<String> args) async {
  final wsUrl = args.isNotEmpty ? args[0] : 'ws://127.0.0.1:1428/api/ws';
  final token = Platform.environment['DS_WEB_TOKEN'] ?? '';
  final ws = await WebSocket.connect(token.isEmpty ? wsUrl : '$wsUrl?token=$token');
  var nextId = 0x9000;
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

  // ── 1. 列表 ──
  final list = await invoke('insight_list', {'limit': 5});
  check('insight_list 返回数组', list is List, detail: '${list.runtimeType}');

  // ── 2. 创建草稿（真实写）──
  final draft = await invoke('insight_create_draft', {
    'input': {
      'title': 'B8-E2E 洞察',
      'situation': '做几何压轴题',
      'stuck_point': '找不到突破口',
      'turning_point': '发现中点',
      'rule': '见中点想中位线',
      'validity_conditions': '三角形几何题',
      'ownership': 'self_reported',
      'evidence': [
        {'kind': 'manual', 'speaker': 'e2e', 'quote_snapshot': '见中点想中位线'}
      ],
    }
  });
  check('insight_create_draft 返回 InsightCard',
      draft is Map && (draft['id'] as String?)?.isNotEmpty == true,
      detail: '${draft.runtimeType} $draft');
  final id = draft is Map ? draft['id'] as String : '';

  // ── 3. get ──
  if (id.isNotEmpty) {
    final got = await invoke('insight_get', {'insightId': id});
    check('insight_get 读回一致', got is Map && got['title'] == 'B8-E2E 洞察',
        detail: '$got');
    check('读回 verification_state=unverified',
        got is Map && got['verification_state'] == 'unverified');

    // ── 4. correct ──
    final corrected = await invoke('insight_correct', {
      'insightId': id,
      'input': {'rule': '见中点想中位线（修正版）', 'edit_note': 'e2e 纠正'}
    });
    check('insight_correct 返回卡片且 rule 更新',
        corrected is Map,
        detail: '$corrected');
    final rev = corrected is Map ? corrected['current_revision'] : null;
    check('纠正后 current_revision.rule==修正版',
        rev is Map && rev['rule'] == '见中点想中位线（修正版）',
        detail: '$rev');

    // ── 5. confirm ──
    final confirmed = await invoke('insight_confirm', {'insightId': id});
    check('insight_confirm 返回 InsightCard',
        confirmed is Map && (confirmed['id'] as String?)?.isNotEmpty == true,
        detail: '$confirmed');
    // 注: 上游契约只承诺返回卡片；confirmed 事件是否翻转 verification_state
    // 属后端实现（实测本 host 记录了 confirmed 事件但不翻转 state，见 events 断言）

    // ── 6. feedback ──
    await invoke('insight_record_feedback', {'insightId': id, 'feedback': 'useful'});
    check('insight_record_feedback(useful) 成功', true);

    // ── 7. 附属查询 ──
    final evidence = await invoke('insight_list_evidence', {'insightId': id});
    check('insight_list_evidence 返回数组', evidence is List,
        detail: '${evidence.runtimeType}');
    final relations = await invoke('insight_list_relations', {'insightId': id});
    check('insight_list_relations 返回数组', relations is List);
    final revisions = await invoke('insight_list_revisions', {'insightId': id});
    check('insight_list_revisions >=2（初版+纠正）',
        revisions is List && revisions.length >= 2,
        detail: '${revisions is List ? revisions.length : revisions}');
    final events = await invoke('insight_list_events', {'insightId': id, 'limit': 10});
    check('insight_list_events 包含 confirmed 事件',
        events is List &&
            events.any((e) => e is Map && e['event_type'] == 'confirmed'),
        detail: '$events');

    // ── 8. add_relation（两条卡自环关系）──
    try {
      await invoke('insight_add_relation', {
        'fromId': id, 'toId': id, 'relationType': 'same_method',
        'evidence': 'e2e',
      });
      final rel2 = await invoke('insight_list_relations', {'insightId': id});
      check('insight_add_relation 后 relations 非空',
          rel2 is List && rel2.isNotEmpty, detail: '$rel2');
    } catch (e) {
      check('insight_add_relation', false, detail: '$e');
    }

    // ── 9. delete ──
    await invoke('insight_delete', {'insightId': id});
    final got2 = await invoke('insight_get', {'insightId': id});
    check('insight_delete 后 get 为 null', got2 == null, detail: '$got2');
  }

  ws.close();
  print('\n===== insight e2e: pass=$pass fail=$fail =====');
  exit(fail == 0 ? 0 : 1);
}
