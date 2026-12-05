// e2e_b8_template.dart — 模板管理真机 e2e（echo LLM 或真实命令）
// 运行: dart run bin/e2e_b8_template.dart [wsUrl]
import 'dart:async';
import 'dart:convert';
import 'dart:io';

Future<void> main(List<String> args) async {
  final wsUrl = args.isNotEmpty ? args[0] : 'ws://127.0.0.1:1428/api/ws';
  final token = Platform.environment['DS_WEB_TOKEN'] ?? '';
  final ws = await WebSocket.connect(token.isEmpty ? wsUrl : '$wsUrl?token=$token');
  var nextId = 0x8000;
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
  final list = await invoke('get_all_custom_templates', {});
  check('get_all_custom_templates 返回数组',
      list is List, detail: '${list.runtimeType}');

  final def = await invoke('get_default_template_id', {});
  check('get_default_template_id 返回 string',
      def is String || def == null, detail: '${def.runtimeType}');

  // ── 2. 创建（真实写命令）──
  final tid = 'b8_e2e_${DateTime.now().millisecondsSinceEpoch}';
  final created = await invoke('create_custom_template', {
    'request': {
      'name': 'B8-E2E 测试模板',
      'description': 'e2e 创建',
      'version': '1.0.0',
      'preview_front': '{{正面}}',
      'preview_back': '{{背面}}',
      'note_type': 'basic',
      'fields': ['正面', '背面'],
      'generation_prompt': '根据 {正面} {背面} 字段生成问答卡片内容',
      'front_template': '{{正面}}',
      'back_template': '{{背面}}',
      'css_style': '',
      'field_extraction_rules': <String, dynamic>{
        '正面': {'field_type': 'Text', 'is_required': true, 'description': '问题'},
        '背面': {'field_type': 'Text', 'is_required': true, 'description': '答案'},
      },
    }
  });
  check('create_custom_template 返回 id string',
      created is String && created.isNotEmpty,
      detail: '${created.runtimeType} $created');
  final newId = created is String ? created : tid;

  // ── 3. 读回 ──
  final got = await invoke('get_custom_template_by_id', {'templateId': newId});
  check('get_custom_template_by_id 读回一致',
      got is Map && got['name'] == 'B8-E2E 测试模板',
      detail: '$got');
  check('读回 is_built_in=false', got is Map && got['is_built_in'] == false);
  check('读回 fields=[正面,背面]',
      got is Map && (got['fields'] as List?)?.join(',') == '正面,背面');

  // ── 4. 更新 ──
  try {
    await invoke('update_custom_template', {
      'templateId': newId,
      'request': {'name': 'B8-E2E 测试模板v2', 'expected_version': '1.0.0'}
    });
    final got2 =
        await invoke('get_custom_template_by_id', {'templateId': newId});
    check('update_custom_template 名称已改',
        got2 is Map && got2['name'] == 'B8-E2E 测试模板v2',
        detail: '$got2');
  } catch (e) {
    check('update_custom_template', false, detail: '$e');
  }

  // ── 5. 设默认 ──
  try {
    await invoke('set_default_template', {'templateId': newId});
    final def2 = await invoke('get_default_template_id', {});
    check('set_default_template 后 default_id==新模板',
        def2 == newId, detail: '$def2 vs $newId');
  } catch (e) {
    check('set_default_template', false, detail: '$e');
  }

  // ── 6. 删除 + 恢复 ──
  final del = await invoke('delete_custom_template', {'templateId': newId});
  check('delete_custom_template 成功', del != null, detail: '$del');
  final got3 = await invoke('get_custom_template_by_id', {'templateId': newId});
  check('删除后 get_by_id 为 null', got3 == null, detail: '$got3');

  // ── 7. 导出（可选存在性检查）──
  if (list is List && list.isNotEmpty) {
    final someId = (list.first as Map)['id'];
    try {
      final exp = await invoke('export_template', {'templateId': someId});
      check('export_template 返回 template_data',
          exp is Map && (exp['template_data'] as String?)?.isNotEmpty == true,
          detail: '$exp');
    } catch (e) {
      check('export_template', false, detail: '$e');
    }
  } else {
    print('SKIP  export_template（模板列表为空）');
  }

  ws.close();
  print('\n===== template e2e: pass=$pass fail=$fail =====');
  exit(fail == 0 ? 0 : 1);
}
