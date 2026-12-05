/// DeepStudent 思维导图数据模型（对齐上游 MindMapDocument JSON v1.0）。
///
/// 上游出处：deep-student/src/features/mindmap/types.ts
/// （MindMapDocument / MindMapNode / MindMapMeta / NodeStyle）。
/// v1 解析容错：children 缺失补 []，未知字段丢弃；回写仅 v1 字段，
/// 足够 builtin-mindmap_update / mindmap_edit_nodes 消费。
library;

import 'dart:convert';

/// 节点样式（上游 NodeStyle 的 v1 子集）。
class NodeStyle {
  final String? bgColor;
  final String? textColor;
  final double? fontSize;
  final String? fontWeight; // 'normal' | 'bold'

  const NodeStyle({this.bgColor, this.textColor, this.fontSize, this.fontWeight});

  bool get isBold => fontWeight == 'bold';

  static NodeStyle? fromJson(Object? raw) {
    if (raw is! Map) return null;
    return NodeStyle(
      bgColor: raw['bgColor'] is String ? raw['bgColor'] as String : null,
      textColor: raw['textColor'] is String ? raw['textColor'] as String : null,
      fontSize: (raw['fontSize'] as num?)?.toDouble(),
      fontWeight: raw['fontWeight'] is String ? raw['fontWeight'] as String : null,
    );
  }

  Map<String, Object?> toJson() => {
        if (bgColor != null) 'bgColor': bgColor,
        if (textColor != null) 'textColor': textColor,
        if (fontSize != null) 'fontSize': fontSize,
        if (fontWeight != null) 'fontWeight': fontWeight,
      };
}

/// 思维导图节点（上游 MindMapNode 的 v1 子集）。
class MindMapNode {
  final String id;
  String text;
  String? note;
  bool completed;
  bool collapsed;
  NodeStyle? style;
  final List<MindMapNode> children;

  MindMapNode({
    required this.id,
    required this.text,
    this.note,
    this.completed = false,
    this.collapsed = false,
    this.style,
    List<MindMapNode>? children,
  }) : children = children ?? [];

  /// 容错解析：children 缺失补 []；非 Map 节点跳过。
  static MindMapNode? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final id = raw['id'];
    final text = raw['text'];
    if (id is! String || id.isEmpty) return null;
    final node = MindMapNode(
      id: id,
      text: text is String ? text : '',
      note: raw['note'] is String ? raw['note'] as String : null,
      completed: raw['completed'] == true,
      collapsed: raw['collapsed'] == true,
      style: NodeStyle.fromJson(raw['style']),
    );
    final kids = raw['children'];
    if (kids is List) {
      for (final k in kids) {
        final child = MindMapNode.fromJson(k);
        if (child != null) node.children.add(child);
      }
    }
    return node;
  }

  Map<String, Object?> toJson() => {
        'id': id,
        'text': text,
        if (note != null && note!.isNotEmpty) 'note': note,
        if (completed) 'completed': true,
        if (collapsed) 'collapsed': true,
        if (style != null) 'style': style!.toJson(),
        'children': [for (final c in children) c.toJson()],
      };

  /// 深度优先遍历（含自身）。
  Iterable<MindMapNode> walk() sync* {
    yield this;
    for (final c in children) {
      yield* c.walk();
    }
  }

  MindMapNode? findById(String nodeId) {
    for (final n in walk()) {
      if (n.id == nodeId) return n;
    }
    return null;
  }

  /// 返回 [parent, index]；找不到返回 null。
  (MindMapNode, int)? findParentOf(String nodeId) {
    for (var i = 0; i < children.length; i++) {
      if (children[i].id == nodeId) return (this, i);
      final deep = children[i].findParentOf(nodeId);
      if (deep != null) return deep;
    }
    return null;
  }

  /// 被折叠隐藏的后代总数（含直接子节点），对齐上游 childCount 语义。
  int collapsedDescendantCount() {
    var n = children.length;
    for (final c in children) {
      n += c.totalDescendantCount();
    }
    return n;
  }

  int totalDescendantCount() {
    var n = 0;
    for (final c in children) {
      n += 1 + c.totalDescendantCount();
    }
    return n;
  }

  /// 深拷贝子树。
  MindMapNode clone() => MindMapNode(
        id: id,
        text: text,
        note: note,
        completed: completed,
        collapsed: collapsed,
        style: style == null
            ? null
            : NodeStyle(
                bgColor: style!.bgColor,
                textColor: style!.textColor,
                fontSize: style!.fontSize,
                fontWeight: style!.fontWeight,
              ),
        children: [for (final c in children) c.clone()],
      );
}

/// 跨分支关联线（上游 MindMapAssociation）。
class MindMapAssociation {
  final String source;
  final String target;
  final String? label;
  const MindMapAssociation({required this.source, required this.target, this.label});

  static MindMapAssociation? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final s = raw['source'];
    final t = raw['target'];
    if (s is! String || t is! String || s.isEmpty || t.isEmpty) return null;
    return MindMapAssociation(
      source: s,
      target: t,
      label: raw['label'] is String ? raw['label'] as String : null,
    );
  }

  Map<String, Object?> toJson() => {
        'source': source,
        'target': target,
        if (label != null) 'label': label,
      };
}

/// 思维导图文档（上游 MindMapDocument）。
class MindMapDocument {
  static const version = '1.0';

  MindMapNode root;
  String? createdAt;
  final List<MindMapAssociation> associations;

  MindMapDocument({required this.root, this.createdAt, this.associations = const []});

  /// 解析 JSON 字符串；非法输入抛 FormatException/ArgumentError。
  static MindMapDocument parse(String json) {
    final raw = jsonDecode(json);
    if (raw is! Map) throw const FormatException('mindmap document must be a JSON object');
    return fromMap(raw);
  }

  static MindMapDocument fromMap(Map raw) {
    final root = MindMapNode.fromJson(raw['root']);
    if (root == null) {
      throw const FormatException('mindmap document missing valid root');
    }
    final meta = raw['meta'];
    final createdAt =
        meta is Map && meta['createdAt'] is String ? meta['createdAt'] as String : null;
    final assocs = <MindMapAssociation>[];
    final a = raw['associations'];
    if (a is List) {
      for (final item in a) {
        final assoc = MindMapAssociation.fromJson(item);
        if (assoc != null) assocs.add(assoc);
      }
    }
    return MindMapDocument(root: root, createdAt: createdAt, associations: assocs);
  }

  Map<String, Object?> toMap() => {
        'version': version,
        'root': root.toJson(),
        'meta': {'createdAt': createdAt ?? DateTime.now().toUtc().toIso8601String()},
        if (associations.isNotEmpty)
          'associations': [for (final a in associations) a.toJson()],
      };

  String serialize() => jsonEncode(toMap());

  /// 统计全部节点数（含根）。
  int get nodeCount => 1 + root.totalDescendantCount();
}
