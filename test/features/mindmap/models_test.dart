/// 数据解析单测：MindMapDocument / MindMapNode / 关联线（对齐上游
/// mindmap-tools.ts 示例 JSON 与 types.ts 契约）。
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import '../../../lib/features/mindmap/models.dart';

void main() {
  // 上游 builtin-mindmap_create 文档示例（精简）。
  const upstreamSample = {
    'version': '1.0',
    'root': {
      'id': 'root',
      'text': 'Python 基础',
      'style': {'fontWeight': 'bold'},
      'children': [
        {
          'id': 'n1',
          'text': '数据类型',
          'style': {'bgColor': '#4FC3F7', 'fontWeight': 'bold'},
          'children': [
            {'id': 'n1-1', 'text': 'int / float', 'note': '整数和浮点数', 'children': []},
            {'id': 'n1-2', 'text': 'str', 'completed': true, 'children': []},
          ],
        },
        {
          'id': 'n2',
          'text': '控制流',
          'style': {'bgColor': '#81C784'},
          'children': [],
        },
      ],
    },
    'meta': {'createdAt': '2026-01-01T00:00:00Z'},
    'associations': [
      {'source': 'n1-1', 'target': 'n2', 'label': '相互依赖'},
      {'source': 'bad', 'target': ''}, // 非法端点，应被过滤
    ],
  };

  group('MindMapDocument.parse', () {
    test('解析上游样例（根/分支/样式/备注/完成态）', () {
      final doc = MindMapDocument.parse(jsonEncode(upstreamSample));
      expect(doc.root.id, 'root');
      expect(doc.root.text, 'Python 基础');
      expect(doc.root.style?.isBold, isTrue);
      expect(doc.root.children.length, 2);
      expect(doc.root.children[0].children.length, 2);
      expect(doc.root.children[0].style?.bgColor, '#4FC3F7');
      expect(doc.root.children[0].children[0].note, '整数和浮点数');
      expect(doc.root.children[0].children[1].completed, isTrue);
      expect(doc.nodeCount, 5);
    });

    test('关联线解析：合法保留、非法过滤', () {
      final doc = MindMapDocument.parse(jsonEncode(upstreamSample));
      expect(doc.associations.length, 1);
      expect(doc.associations.first.source, 'n1-1');
      expect(doc.associations.first.label, '相互依赖');
    });

    test('children 缺失补空数组（normalizeLayoutRoot 契约）', () {
      final doc = MindMapDocument.parse(jsonEncode({
        'version': '1.0',
        'root': {'id': 'root', 'text': '单节点'},
        'meta': {},
      }));
      expect(doc.root.children, isEmpty);
      expect(doc.nodeCount, 1);
    });

    test('未知字段不致命', () {
      final doc = MindMapDocument.parse(jsonEncode({
        'version': '1.0',
        'root': {
          'id': 'root',
          'text': 'x',
          'blankedRanges': [
            {'start': 0, 'end': 3}
          ],
          'refs': [
            {'sourceId': 'note_abc', 'type': 'note', 'name': '笔记'}
          ],
          'priority': 1,
          'progress': 50,
          'children': [
            {'id': 'a', 'text': 'a', 'anchors': [], 'unknown': 1}
          ],
        },
        'meta': {'theme': 'dark'},
      }));
      expect(doc.root.children.first.id, 'a');
    });

    test('非法输入抛异常', () {
      expect(() => MindMapDocument.parse('not json'), throwsFormatException);
      expect(() => MindMapDocument.parse('[]'), throwsFormatException);
      expect(
          () => MindMapDocument.parse(jsonEncode({'version': '1.0', 'meta': {}})),
          throwsFormatException);
    });

    test('节点缺 id/text 被跳过或容错', () {
      final doc = MindMapDocument.parse(jsonEncode({
        'version': '1.0',
        'root': {
          'id': 'root',
          'text': 'r',
          'children': [
            {'text': 'no id'},
            {'id': 'ok', 'text': 'fine'},
          ],
        },
        'meta': {},
      }));
      expect(doc.root.children.map((c) => c.id), ['ok']);
    });
  });

  group('MindMapDocument.serialize', () {
    test('序列化回环保真（v1 字段）', () {
      final doc = MindMapDocument.parse(jsonEncode(upstreamSample));
      final round = MindMapDocument.parse(doc.serialize());
      expect(round.root.text, doc.root.text);
      expect(round.root.children.length, doc.root.children.length);
      expect(round.associations.length, doc.associations.length);
      expect(round.root.children[0].style?.bgColor, '#4FC3F7');
    });

    test('回写包含 version/meta/root，符合 builtin-mindmap_update 输入', () {
      final doc = MindMapDocument.parse(jsonEncode(upstreamSample));
      final map = doc.toMap();
      expect(map['version'], '1.0');
      expect((map['meta'] as Map)['createdAt'], isA<String>());
      expect((map['root'] as Map)['id'], 'root');
    });
  });

  group('节点查找与编辑辅助', () {
    test('findById / findParentOf / 折叠后代计数', () {
      final doc = MindMapDocument.parse(jsonEncode(upstreamSample));
      expect(doc.root.findById('n1-1')?.text, 'int / float');
      expect(doc.root.findById('nope'), isNull);
      final parent = doc.root.findParentOf('n1-2');
      expect(parent, isNotNull);
      expect(parent!.$1.id, 'n1');
      expect(parent.$2, 1);
      // 折叠 n1 → 隐藏 2 个后代
      doc.root.children[0].collapsed = true;
      expect(doc.root.children[0].collapsedDescendantCount(), 2);
    });

    test('clone 深拷贝', () {
      final doc = MindMapDocument.parse(jsonEncode(upstreamSample));
      final copy = doc.root.clone();
      copy.children[0].text = 'changed';
      expect(doc.root.children[0].text, '数据类型');
      expect(copy.children[0].children.length, 2);
    });
  });
}
