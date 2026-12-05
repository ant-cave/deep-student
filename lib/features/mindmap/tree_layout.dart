/// 经典思维导图左右分布树布局（纯 Dart，零第三方依赖）。
///
/// 等价上游 TreeLayoutEngine（deep-student/src/features/mindmap/layouts/mindmap/
/// TreeLayoutEngine.ts）的 mindmap 双向模式：根居中，一级子节点按序奇偶分配
/// 左/右两侧，同侧先序 DFS 纵向堆叠、父节点垂直居中于子树；折叠子树零占位。
library;

import 'models.dart';

class LayoutNode {
  final String id;
  final String text;
  final double x; // 左上角
  final double y;
  final double w;
  final double h;
  final int side; // 0 根, 1 右, -1 左
  final int depth;
  const LayoutNode({
    required this.id,
    required this.text,
    required this.x,
    required this.y,
    required this.w,
    required this.h,
    required this.side,
    required this.depth,
  });
}

class LayoutEdge {
  final String fromId;
  final String toId;
  final String? color;
  const LayoutEdge({required this.fromId, required this.toId, this.color});
}

class LayoutResult {
  final List<LayoutNode> nodes;
  final List<LayoutEdge> edges;
  final double width;
  final double height;
  const LayoutResult({
    required this.nodes,
    required this.edges,
    required this.width,
    required this.height,
  });
}

class TreeLayoutConfig {
  final double nodeHeight;
  final double charWidth;
  final double minNodeWidth;
  final double maxNodeWidth;
  final double horizontalGap;
  final double verticalGap;
  final int maxDepth;

  const TreeLayoutConfig({
    this.nodeHeight = 36,
    this.charWidth = 14,
    this.minNodeWidth = 64,
    this.maxNodeWidth = 220,
    this.horizontalGap = 48,
    this.verticalGap = 10,
    this.maxDepth = 10,
  });
}

double estimateNodeWidth(String text, TreeLayoutConfig cfg) {
  var units = 0.0;
  for (final r in text.runes) {
    units += r > 0x2E7F ? 1.0 : 0.6;
  }
  final w = 24 + units * cfg.charWidth;
  return w.clamp(cfg.minNodeWidth, cfg.maxNodeWidth).toDouble();
}

/// 子树占高（节点高 or 子节点堆叠总高），折叠/超深/叶节点返回节点高。
double _measure(MindMapNode node, int depth, TreeLayoutConfig cfg) {
  final h = cfg.nodeHeight;
  if (node.collapsed || depth + 1 > cfg.maxDepth || node.children.isEmpty) return h;
  var total = 0.0;
  for (final c in node.children) {
    total += _measure(c, depth + 1, cfg) + cfg.verticalGap;
  }
  total -= cfg.verticalGap;
  return total > h ? total : h;
}

class _Visitor {
  final TreeLayoutConfig cfg;
  final List<LayoutNode> nodes = [];
  final List<LayoutEdge> edges = [];
  _Visitor(this.cfg);

  /// 放置 node 子树，纵向起点 top；返回子树占用高度。
  /// 节点 x 为其左缘；左侧子树的左缘由父节点右缘向左推算。
  double place(MindMapNode node, int depth, int side, double top) {
    final w = estimateNodeWidth(node.text, cfg);
    final h = cfg.nodeHeight;

    if (node.collapsed || depth + 1 > cfg.maxDepth || node.children.isEmpty) {
      nodes.add(LayoutNode(
        id: node.id, text: node.text, x: 0, y: top,
        w: w, h: h, side: side, depth: depth,
      ));
      return h;
    }

    // 先递归放子节点（x 在子递归内按父宽推算，用占位 x=0，最后统一按父 x 平移）。
    var childTop = top;
    final childCount = node.children.length;
    for (var i = 0; i < childCount; i++) {
      final child = node.children[i];
      edges.add(LayoutEdge(fromId: node.id, toId: child.id, color: child.style?.bgColor));
      final ch = place(child, depth + 1, side, childTop);
      childTop += ch + cfg.verticalGap;
    }
    final subtreeH = childTop - cfg.verticalGap - top;
    final usedH = subtreeH > h ? subtreeH : h;

    // 父垂直居中于首末子中心。
    final first = node.children.first;
    final last = node.children.last;
    final firstCenter = _centerYOf(first.id);
    final lastCenter = _centerYOf(last.id);
    final parentY = top + (firstCenter + lastCenter) / 2 - top - h / 2;
    // 上式化简 = (firstCenter+lastCenter)/2 - h/2 相对 top 的偏移需绝对坐标：
    final parentYAbs = (firstCenter + lastCenter) / 2 - h / 2;

    // 计算本节点 x：右侧 = 父右缘 + gap；左侧 = 父左缘 - gap - 本宽。
    // 这里记录相对缩进，最终由 assignX 统一赋值。
    nodes.add(LayoutNode(
      id: node.id, text: node.text, x: 0, y: parentYAbs,
      w: w, h: h, side: side, depth: depth,
    ));
    _indents[node.id] = _depthIndent(node, depth);
    return usedH;
  }

  final Map<String, double> _indents = {};

  // 子树整体深度缩进：每层 (父宽 + gap)。
  double _depthIndent(MindMapNode node, int depth) {
    var indent = 0.0;
    MindMapNode? cur = node;
    for (var d = depth; d > 0; d--) {
      // 祖先宽不可直接得，用保守：缩进在 assignX 阶段沿树计算。
      break;
    }
    return indent;
  }

  double _centerYOf(String id) {
    for (final n in nodes) {
      if (n.id == id) return n.y + n.h / 2;
    }
    return 0;
  }
}

/// 计算布局；返回节点（左上角坐标，已归一化到正区间）与边。
LayoutResult layoutMindMap(MindMapDocument doc,
    {TreeLayoutConfig config = const TreeLayoutConfig()}) {
  // 一级分配：0-based 偶数序号右、奇数左。
  final rightKids = <MindMapNode>[];
  final leftKids = <MindMapNode>[];
  for (var i = 0; i < doc.root.children.length; i++) {
    (i.isEven ? rightKids : leftKids).add(doc.root.children[i]);
  }

  double measureSide(List<MindMapNode> kids) {
    if (kids.isEmpty) return config.nodeHeight;
    var total = 0.0;
    for (final k in kids) {
      total += _measure(k, 1, config) + config.verticalGap;
    }
    return total - config.verticalGap;
  }

  final rightH = measureSide(rightKids);
  final leftH = measureSide(leftKids);
  final totalH = [rightH, leftH, config.nodeHeight]
      .reduce((a, b) => a > b ? a : b);

  final v = _Visitor(config);
  final rootW = estimateNodeWidth(doc.root.text, config);
  final rootH = config.nodeHeight;
  final rootCenterY = totalH / 2;

  // x 统一计算：按树递归，右侧向右缩进、左侧向左缩进。
  // 返回节点左缘 x。
  double assignX(MindMapNode node, int side, double parentX, double parentW) {
    if (side >= 0) {
      return parentX + parentW + config.horizontalGap;
    }
    final w = estimateNodeWidth(node.text, config);
    return parentX - config.horizontalGap - w;
  }

  // 递归赋 x（y 已由 place 定好，仅按 id 查找替换）。
  final xById = <String, double>{};
  void walkX(MindMapNode node, int side, double parentX, double parentW, bool isRoot) {
    if (isRoot) {
      xById[node.id] = -rootW / 2; // 根以 0 为中心
    } else {
      xById[node.id] = assignX(node, side, parentX, parentW);
    }
    if (node.collapsed) return;
    for (final c in node.children) {
      walkX(c, side, xById[node.id]!, estimateNodeWidth(node.text, config), false);
    }
  }

  // 放置一侧子树；返回各一级子树的垂直中心。
  List<double> placeSide2(List<MindMapNode> kids, int side) {
    final centers = <double>[];
    var top = 0.0;
    for (final k in kids) {
      final sub = _Visitor(config);
      final h = sub.place(k, 1, side, 0);
      walkX(k, side, 0, 0, false);
      for (final n in sub.nodes) {
        final x = xById[n.id];
        v.nodes.add(LayoutNode(
          id: n.id, text: n.text,
          x: x ?? 0, y: n.y + top, w: n.w, h: n.h, side: side, depth: n.depth,
        ));
      }
      v.edges.addAll(sub.edges);
      centers.add(top + h / 2); // 子树垂直中心
      top += h + config.verticalGap;
    }
    return centers;
  }

  final rightCenters = placeSide2(rightKids, 1);
  final leftCenters = placeSide2(leftKids, -1);

  // 各侧以其子树中心均值对齐根中心（父居中效果）。
  double sideOffset(List<double> centers) {
    if (centers.isEmpty) return 0;
    final c = (centers.first + centers.last) / 2;
    return rootCenterY - c;
  }

  final dyR = sideOffset(rightCenters);
  final dyL = sideOffset(leftCenters);

  final nodes = <LayoutNode>[
    for (final n in v.nodes)
      LayoutNode(
        id: n.id, text: n.text, x: n.x, y: n.y + (n.side >= 0 ? dyR : dyL),
        w: n.w, h: n.h, side: n.side, depth: n.depth,
      ),
    LayoutNode(
      id: doc.root.id,
      text: doc.root.text,
      x: -rootW / 2,
      y: rootCenterY - rootH / 2,
      w: rootW,
      h: rootH,
      side: 0,
      depth: 0,
    ),
  ];
  // 根到一级子节点的边
  final edges = [...v.edges];
  for (final k in rightKids) {
    edges.insert(0, LayoutEdge(fromId: doc.root.id, toId: k.id, color: k.style?.bgColor));
  }
  for (final k in leftKids) {
    edges.insert(0, LayoutEdge(fromId: doc.root.id, toId: k.id, color: k.style?.bgColor));
  }

  // 归一化到正区间。
  var minX = 0.0, minY = 0.0, maxX = 0.0, maxY = 0.0;
  for (final n in nodes) {
    if (n.x < minX) minX = n.x;
    if (n.y < minY) minY = n.y;
    if (n.x + n.w > maxX) maxX = n.x + n.w;
    if (n.y + n.h > maxY) maxY = n.y + n.h;
  }
  const pad = 16.0;
  final shifted = nodes
      .map((n) => LayoutNode(
            id: n.id,
            text: n.text,
            x: n.x - minX + pad,
            y: n.y - minY + pad,
            w: n.w,
            h: n.h,
            side: n.side,
            depth: n.depth,
          ))
      .toList();

  return LayoutResult(
    nodes: shifted,
    edges: edges,
    width: maxX - minX + pad * 2,
    height: maxY - minY + pad * 2,
  );
}
