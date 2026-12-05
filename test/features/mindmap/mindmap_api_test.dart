/// mindmap_api 单测：引用抽取（回复文本 / tool_call 事件 payload）与操作组装。
import 'package:flutter_test/flutter_test.dart';
import '../../../lib/features/mindmap/mindmap_api.dart';

void main() {
  group('extractMindmapRef', () {
    test('标准引用 [思维导图:mv_xxx:标题]', () {
      final ref = extractMindmapRef('已创建知识导图 [思维导图:mv_abc123:Python基础]，包含三个分支。');
      expect(ref, isNotNull);
      expect(ref!.versionId, 'mv_abc123');
      expect(ref.title, 'Python基础');
    });

    test('无标题引用 [思维导图:mv_xxx]', () {
      final ref = extractMindmapRef('导图 [思维导图:mv_xyz789] 已生成');
      expect(ref!.versionId, 'mv_xyz789');
      expect(ref.title, '思维导图');
    });

    test('带节点定位引用 [思维导图:mv_xxx#节点:标题] 仍取 versionId', () {
      final ref = extractMindmapRef('详见 [思维导图:mv_a1#数据类型:标题] 此处');
      expect(ref!.versionId, 'mv_a1');
    });

    test('无引用返回 null', () {
      expect(extractMindmapRef('普通回复，没有引用'), isNull);
    });
  });

  group('extractRefFromToolEvent', () {
    test('tool_call end + toolOutput JSON 字符串', () {
      final ref = extractRefFromToolEvent({
        'type': 'tool_call',
        'phase': 'end',
        'toolName': 'builtin-mindmap_create',
        'result': '{"toolOutput":"{\\"id\\":\\"mm_1\\",\\"versionId\\":\\"mv_9x\\",\\"title\\":\\"测试\\"}"}',
      });
      expect(ref, isNotNull);
      expect(ref!.mindmapId, 'mm_1');
      expect(ref.versionId, 'mv_9x');
      expect(ref.title, '测试');
    });

    test('toolOutput 直接对象', () {
      final ref = extractRefFromToolEvent({
        'type': 'tool_call',
        'phase': 'end',
        'toolName': 'builtin-mindmap_create',
        'result': {'toolOutput': {'id': 'mm_2', 'versionId': 'mv_ok', 'title': 'T'}},
      });
      expect(ref!.versionId, 'mv_ok');
    });

    test('非 mindmap 工具 / 非结束帧返回 null', () {
      expect(extractRefFromToolEvent({
        'type': 'tool_call', 'phase': 'end', 'toolName': 'builtin-web_search',
        'result': {'toolOutput': {'versionId': 'mv_1'}},
      }), isNull);
      expect(extractRefFromToolEvent({
        'type': 'tool_call', 'phase': 'start', 'toolName': 'builtin-mindmap_create',
      }), isNull);
      expect(extractRefFromToolEvent({
        'type': 'thinking', 'phase': 'chunk',
      }), isNull);
    });

    test('缺 versionId 返回 null', () {
      expect(extractRefFromToolEvent({
        'type': 'tool_call', 'phase': 'end',
        'toolName': 'builtin-mindmap_create',
        'result': {'toolOutput': {'id': 'mm_3'}},
      }), isNull);
    });
  });

  group('操作组装（对齐 builtin-mindmap_edit_nodes schema）', () {
    test('add_node', () {
      final op = MindmapApi.addNodeOp('n1', '新节点', index: 2);
      expect(op['type'], 'add_node');
      expect(op['parent_id'], 'n1');
      expect((op['data'] as Map)['text'], '新节点');
      expect(op['index'], 2);
    });

    test('update_node patch', () {
      final op = MindmapApi.updateNodeOp('n2', {'completed': true, 'text': '改'});
      expect(op['node_id'], 'n2');
      expect((op['patch'] as Map)['completed'], true);
    });

    test('delete_node', () {
      final op = MindmapApi.deleteNodeOp('n4');
      expect(op, {'type': 'delete_node', 'node_id': 'n4'});
    });
  });
}
