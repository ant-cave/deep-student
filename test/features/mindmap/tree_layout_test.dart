/// 布局单测：左右分配、无重叠、父居中、折叠子树零占位。
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import '../../../lib/features/mindmap/models.dart';
import '../../../lib/features/mindmap/tree_layout.dart';

MindMapDocument _doc(Map<String, dynamic> json) =>
    MindMapDocument.parse(jsonEncode(json));

final simple = {
  'version': '1.0',
  'root': {
    'id': 'root',
    'text': '根',
    'children': [
      {
        'id': 'r1',
        'text': '右一',
        'children': [
          {'id': 'r1-1', 'text': '孙一', 'children': []},
          {'id': 'r1-2', 'text': '孙二', 'children': []},
        ],
      },
      {'id': 'l1', 'text': '左一', 'children': []},
      {'id': 'r2', 'text': '右二', 'children': []},
      {'id': 'l2', 'text': '左二', 'children': []},
    ],
  },
  'meta': {},
};

void main() {
  group('layoutMindMap', () {
    test('根居中且 side=0，一级左右分配（偶右奇左）', () {
      final r = layoutMindMap(_doc(simple));
      final root = r.nodes.firstWhere((n) => n.id == 'root');
      expect(root.side, 0);
      // 右：r1(0), r2(2)；左：l1(1), l2(3)
      expect(r.nodes.firstWhere((n) => n.id == 'r1').side, 1);
      expect(r.nodes.firstWhere((n) => n.id == 'r2').side, 1);
      expect(r.nodes.firstWhere((n) => n.id == 'l1').side, -1);
      expect(r.nodes.firstWhere((n) => n.id == 'l2').side, -1);
    });

    test('所有节点在画布内、坐标非负', () {
      final r = layoutMindMap(_doc(simple));
      for (final n in r.nodes) {
        expect(n.x, greaterThanOrEqualTo(0));
        expect(n.y, greaterThanOrEqualTo(0));
        expect(n.x + n.w, lessThanOrEqualTo(r.width));
        expect(n.y + n.h, lessThanOrEqualTo(r.height));
      }
      expect(r.width, greaterThan(0));
      expect(r.height, greaterThan(0));
    });

    test('同层（同深度列）节点纵向不重叠', () {
      final r = layoutMindMap(_doc(simple));
      final byDepth = <int, List<LayoutNode>>{};
      for (final n in r.nodes) {
        byDepth.putIfAbsent(n.depth, () => []).add(n);
      }
      for (final entry in byDepth.entries) {
        // 同层同侧在同一水平带内；左/右两侧是不同列，允许纵向重叠。
        final bySide = <int, List<LayoutNode>>{};
        for (final n in entry.value) {
          bySide.putIfAbsent(n.side, () => []).add(n);
        }
        for (final col in bySide.values) {
          col.sort((a, b) => a.y.compareTo(b.y));
          for (var i = 1; i < col.length; i++) {
            expect(col[i].y,
                greaterThanOrEqualTo(col[i - 1].y + col[i - 1].h - 0.5),
                reason: 'depth ${entry.key} side ${col[i].side} overlap');
          }
        }
      }
    });

    test('父节点垂直居中于子树（孙节点中心均值 ≈ 父中心）', () {
      final r = layoutMindMap(_doc(simple));
      double cy(LayoutNode n) => n.y + n.h / 2;
      final r1 = r.nodes.firstWhere((n) => n.id == 'r1');
      final s1 = r.nodes.firstWhere((n) => n.id == 'r1-1');
      final s2 = r.nodes.firstWhere((n) => n.id == 'r1-2');
      final mid = (cy(s1) + cy(s2)) / 2;
      expect((cy(r1) - mid).abs(), lessThan(1.0));
    });

    test('边覆盖全部父子对，颜色取子节点 bgColor', () {
      final doc = _doc({
        'version': '1.0',
        'root': {
          'id': 'root',
          'text': '根',
          'children': [
            {
              'id': 'a',
              'text': 'a',
              'style': {'bgColor': '#FFB74D'},
              'children': [],
            },
          ],
        },
        'meta': {},
      });
      final r = layoutMindMap(doc);
      expect(r.edges.length, 1);
      expect(r.edges.first.fromId, 'root');
      expect(r.edges.first.toId, 'a');
      expect(r.edges.first.color, '#FFB74D');
    });

    test('折叠子树零占位：折叠节点仍出现，其后代不出现', () {
      final doc = _doc({
        'version': '1.0',
        'root': {
          'id': 'root',
          'text': '根',
          'children': [
            {
              'id': 'c',
              'text': '折叠分支',
              'collapsed': true,
              'children': [
                {'id': 'hidden1', 'text': 'h1', 'children': []},
                {'id': 'hidden2', 'text': 'h2', 'children': []},
              ],
            },
          ],
        },
        'meta': {},
      });
      final r = layoutMindMap(doc);
      expect(r.nodes.any((n) => n.id == 'c'), isTrue);
      expect(r.nodes.any((n) => n.id == 'hidden1'), isFalse);
      expect(r.nodes.any((n) => n.id == 'hidden2'), isFalse);
      // 折叠分支无出边
      expect(r.edges.where((e) => e.fromId == 'c'), isEmpty);
    });

    test('空根可布局', () {
      final r = layoutMindMap(_doc({
        'version': '1.0',
        'root': {'id': 'root', 'text': '只有根'},
        'meta': {},
      }));
      expect(r.nodes.length, 1);
      expect(r.edges, isEmpty);
    });

    test('深度截断：超过 maxDepth 的后代不占位', () {
      Map<String, Object?> chain(int depth, String id) {
        final child = depth >= 9
            ? <Map<String, Object?>>[]
            : [chain(depth + 1, '${id}_d$depth')];
        return {
          'id': id,
          'text': id,
          'children': child,
        };
      }

      final r = layoutMindMap(_doc({
        'version': '1.0',
        'root': chain(0, 'root'),
        'meta': {},
      }), config: const TreeLayoutConfig(maxDepth: 3));
      final ids = r.nodes.map((n) => n.id).toSet();
      expect(ids.contains('root'), isTrue);
      // maxDepth=3 → depth 4 及以下不出现
      expect(ids.any((id) => id.endsWith('_d3')), isFalse);
    });
  });

  group('estimateNodeWidth', () {
    test('CJK 更宽，且有上下限', () {
      final cfg = const TreeLayoutConfig();
      final cjk = estimateNodeWidth('中文八个字', cfg);
      final ascii = estimateNodeWidth('abcdefgh', cfg);
      expect(cjk, greaterThan(ascii));
      expect(estimateNodeWidth('', cfg), cfg.minNodeWidth);
      expect(estimateNodeWidth('超长' * 200, cfg), cfg.maxNodeWidth);
    });
  });
}
