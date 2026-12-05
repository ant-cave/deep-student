/// 思维导图页面：InteractiveViewer 画布 + 节点编辑操作条 + 对话生成命令链。
///
/// 对齐上游 MindMapCanvas / MobileNodeToolbar / dispatchMindMapAiAction 的
/// 移动端精简形态。零新增依赖：自建树布局 + CustomPaint 贝塞尔边。
library;

import 'dart:convert';

import 'package:flutter/material.dart';

import '../../client.dart';
import 'mindmap_api.dart';
import 'models.dart';
import 'tree_layout.dart';

/// 逻辑编辑动作（UI → 模型），便于测试与后续接 Host。
enum MindmapEditAction { addChild, updateText, toggleCompleted, toggleCollapsed, delete }

/// 对 MindMapDocument 应用一次编辑（纯函数式返回新状态不必要，就地改 + 返回 bool）。
bool applyEdit(MindMapDocument doc, MindmapEditAction action, String nodeId,
    {String? text}) {
  switch (action) {
    case MindmapEditAction.addChild:
      final node = doc.root.findById(nodeId);
      if (node == null) return false;
      node.children.add(MindMapNode(
        id: 'n_${DateTime.now().microsecondsSinceEpoch}',
        text: text?.isNotEmpty == true ? text! : '新节点',
      ));
      return true;
    case MindmapEditAction.updateText:
      final node = doc.root.findById(nodeId);
      if (node == null || text == null) return false;
      node.text = text;
      return true;
    case MindmapEditAction.toggleCompleted:
      final node = doc.root.findById(nodeId);
      if (node == null) return false;
      node.completed = !node.completed;
      return true;
    case MindmapEditAction.toggleCollapsed:
      final node = doc.root.findById(nodeId);
      if (node == null || node.children.isEmpty) return false;
      node.collapsed = !node.collapsed;
      return true;
    case MindmapEditAction.delete:
      if (nodeId == doc.root.id) return false;
      final parent = doc.root.findParentOf(nodeId);
      if (parent == null) return false;
      parent.$1.children.removeAt(parent.$2);
      return true;
  }
}

/// 将本地编辑映射为 mindmap_edit_nodes 操作（对齐上游 operation 形状）。
List<Map<String, Object?>> editToOperations(
    MindMapDocument doc, MindmapEditAction action, String nodeId,
    {String? text}) {
  switch (action) {
    case MindmapEditAction.addChild:
      return [MindmapApi.addNodeOp(nodeId, text?.isNotEmpty == true ? text! : '新节点')];
    case MindmapEditAction.updateText:
      return [MindmapApi.updateNodeOp(nodeId, {'text': text ?? ''})];
    case MindmapEditAction.toggleCompleted:
      final n = doc.root.findById(nodeId);
      return [MindmapApi.updateNodeOp(nodeId, {'completed': n?.completed == true})];
    case MindmapEditAction.toggleCollapsed:
      final n = doc.root.findById(nodeId);
      return [MindmapApi.updateNodeOp(nodeId, {'collapsed': n?.collapsed == true})];
    case MindmapEditAction.delete:
      return [MindmapApi.deleteNodeOp(nodeId)];
  }
}

class MindmapPage extends StatefulWidget {
  final DsProtocolClient client;
  const MindmapPage({super.key, required this.client});
  @override
  State<MindmapPage> createState() => _MindmapPageState();
}

class _MindmapPageState extends State<MindmapPage> {
  MindMapDocument? doc;
  LayoutResult? layout;
  String? selectedId;
  bool pendingSync = false; // 本地编辑未同步到 Host
  String status = '';
  MindmapApi? _api;

  MindmapApi get api => _api ??= MindmapApi(widget.client);

  @override
  void initState() {
    super.initState();
    // 内置示例，保证离线可用。
    doc = MindMapDocument.parse(jsonEncode({
      'version': '1.0',
      'root': {
        'id': 'root',
        'text': '示例导图',
        'children': [
          {
            'id': 'n1',
            'text': '分支一',
            'style': {'bgColor': '#4FC3F7', 'fontWeight': 'bold'},
            'children': [
              {'id': 'n1-1', 'text': '子节点', 'children': []},
            ],
          },
          {
            'id': 'n2',
            'text': '分支二',
            'style': {'bgColor': '#81C784'},
            'children': [],
          },
        ],
      },
      'meta': {'createdAt': DateTime.now().toUtc().toIso8601String()},
    }));
    _relayout();
  }

  void _relayout() {
    final d = doc;
    if (d == null) return;
    setState(() => layout = layoutMindMap(d));
  }

  Future<void> _loadFromHost() async {
    final ctrl = TextEditingController();
    final ref = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('加载导图'),
        content: TextField(
          controller: ctrl,
          decoration: const InputDecoration(hintText: 'mv_xxx 或 mm_xxx'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('取消')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
              child: const Text('加载')),
        ],
      ),
    );
    if (ref == null || ref.isEmpty) return;
    setState(() => status = '加载中…');
    final res = await api.loadContent(ref);
    if (!mounted) return;
    if (res.value != null) {
      setState(() {
        doc = res.value;
        pendingSync = false;
        status = '已加载 $ref';
      });
      _relayout();
    } else {
      setState(() => status = '加载失败：${res.error}');
    }
  }

  Future<void> _generateFromChat() async {
    final ctrl = TextEditingController();
    final topic = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('从对话生成导图'),
        content: TextField(
          controller: ctrl,
          decoration: const InputDecoration(hintText: '输入主题，如：Python 基础'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('取消')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
              child: const Text('发送')),
        ],
      ),
    );
    if (topic == null || topic.isEmpty) return;
    setState(() => status = '已发送生成指令，等待 agent 调 mindmap 工具…');
    // v1：命令链注册监听的部分在 chat 页统一处理（chat_v2_event_<sid>），
    // 此处展示提示；用户从对话点引用或输入 mv_ id 加载。
    final res = await api.requestGeneration('default', topic);
    if (!mounted) return;
    setState(() {
      status = res.ok
          ? '已发送。生成完成后，在对话中点击 [思维导图:mv_xxx] 或在此输入 mv_ id 加载。'
          : '发送失败：${res.error}';
    });
  }

  Future<void> _applyEdit(MindmapEditAction action, String nodeId,
      {String? text}) async {
    final d = doc;
    if (d == null) return;
    if (!applyEdit(d, action, nodeId, text: text)) return;
    _relayout();
    final ops = editToOperations(d, action, nodeId, text: text);
    // mindmapId 未知时（本地示例/仅 mv 引用）只做本地编辑。
    final res = await api.editNodes(d.root.id.startsWith('mm_') ? d.root.id : '', ops);
    if (!mounted) return;
    setState(() {
      pendingSync = !(res.ok);
      status = res.ok ? '已同步到 Host' : '本地已编辑，未同步：${res.error}';
    });
  }

  void _showNodeToolbar() {
    final d = doc;
    if (d == null || selectedId == null) return;
    showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.add),
              title: const Text('添加子节点'),
              onTap: () async {
                Navigator.pop(ctx);
                final ctrl = TextEditingController();
                final text = await showDialog<String>(
                  context: context,
                  builder: (c2) => AlertDialog(
                    title: const Text('新子节点'),
                    content: TextField(controller: ctrl, autofocus: true),
                    actions: [
                      TextButton(onPressed: () => Navigator.pop(c2), child: const Text('取消')),
                      FilledButton(
                          onPressed: () => Navigator.pop(c2, ctrl.text.trim()),
                          child: const Text('确定')),
                    ],
                  ),
                );
                if (text != null) _applyEdit(MindmapEditAction.addChild, selectedId!, text: text);
              },
            ),
            ListTile(
              leading: const Icon(Icons.edit),
              title: const Text('重命名'),
              onTap: () async {
                Navigator.pop(ctx);
                final ctrl = TextEditingController(text: d.root.findById(selectedId!)?.text);
                final text = await showDialog<String>(
                  context: context,
                  builder: (c2) => AlertDialog(
                    title: const Text('重命名'),
                    content: TextField(controller: ctrl, autofocus: true),
                    actions: [
                      TextButton(onPressed: () => Navigator.pop(c2), child: const Text('取消')),
                      FilledButton(
                          onPressed: () => Navigator.pop(c2, ctrl.text.trim()),
                          child: const Text('确定')),
                    ],
                  ),
                );
                if (text != null && text.isNotEmpty) {
                  _applyEdit(MindmapEditAction.updateText, selectedId!, text: text);
                }
              },
            ),
            ListTile(
              leading: const Icon(Icons.check_circle_outline),
              title: const Text('切换完成'),
              onTap: () {
                Navigator.pop(ctx);
                _applyEdit(MindmapEditAction.toggleCompleted, selectedId!);
              },
            ),
            ListTile(
              leading: const Icon(Icons.unfold_less),
              title: const Text('折叠/展开'),
              onTap: () {
                Navigator.pop(ctx);
                _applyEdit(MindmapEditAction.toggleCollapsed, selectedId!);
              },
            ),
            ListTile(
              leading: const Icon(Icons.delete_outline),
              title: const Text('删除节点'),
              onTap: () {
                Navigator.pop(ctx);
                _applyEdit(MindmapEditAction.delete, selectedId!);
              },
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = layout;
    return Scaffold(
      appBar: AppBar(
        title: Text(doc?.root.text ?? '思维导图'),
        actions: [
          IconButton(icon: const Icon(Icons.forum_outlined), tooltip: '从对话生成', onPressed: _generateFromChat),
          IconButton(icon: const Icon(Icons.download_outlined), tooltip: '加载 mv_/mm_', onPressed: _loadFromHost),
          IconButton(icon: const Icon(Icons.refresh), tooltip: '重新布局', onPressed: _relayout),
        ],
      ),
      body: Column(
        children: [
          if (status.isNotEmpty)
            Padding(
              padding: const EdgeInsets.all(8),
              child: Row(children: [
                if (pendingSync)
                  const Padding(
                    padding: EdgeInsets.only(right: 8),
                    child: Icon(Icons.sync_problem, size: 16, color: Colors.orange),
                  ),
                Expanded(child: Text(status, style: Theme.of(context).textTheme.bodySmall)),
              ]),
            ),
          Expanded(
            child: l == null
                ? const Center(child: Text('无内容'))
                : InteractiveViewer(
                    constrained: false,
                    boundaryMargin: const EdgeInsets.all(400),
                    maxScale: 3,
                    child: SizedBox(
                      width: l.width,
                      height: l.height,
                      child: Stack(
                        children: [
                          CustomPaint(
                            size: Size(l.width, l.height),
                            painter: _EdgePainter(layout: l, nodeById: {
                              for (final n in l.nodes) n.id: n,
                            }),
                          ),
                          for (final n in l.nodes)
                            Positioned(
                              left: n.x,
                              top: n.y,
                              child: GestureDetector(
                                onTap: () => setState(() => selectedId = n.id),
                                onLongPress: () {
                                  selectedId = n.id;
                                  _showNodeToolbar();
                                },
                                child: _NodeCard(
                                  node: n,
                                  selected: n.id == selectedId,
                                  collapsedCount: _collapsedCount(n.id),
                                  completed: doc?.root.findById(n.id)?.completed ?? false,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              child: Row(
                children: [
                  Text('节点 ${doc?.nodeCount ?? 0}',
                      style: Theme.of(context).textTheme.bodySmall),
                  const Spacer(),
                  if (selectedId != null)
                    FilledButton.tonalIcon(
                      onPressed: _showNodeToolbar,
                      icon: const Icon(Icons.tune, size: 18),
                      label: const Text('编辑选中节点'),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  int? _collapsedCount(String id) {
    final n = doc?.root.findById(id);
    if (n == null || !n.collapsed) return null;
    return n.collapsedDescendantCount();
  }
}

class _NodeCard extends StatelessWidget {
  final LayoutNode node;
  final bool selected;
  final int? collapsedCount;
  final bool completed;
  const _NodeCard({
    required this.node,
    required this.selected,
    this.collapsedCount,
    this.completed = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: BoxConstraints(minWidth: node.w, maxWidth: node.w + 8),
      child: Material(
        color: _bgColor(),
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: () {},
          child: Container(
            constraints: BoxConstraints(minHeight: node.h),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: selected ? Colors.blueAccent : Colors.transparent,
                width: 2,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: Text(
                    node.text,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      decoration:
                          completed ? TextDecoration.lineThrough : null,
                      color: Colors.white,
                    ),
                  ),
                ),
                if (collapsedCount != null) ...[
                  const SizedBox(width: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                    decoration: BoxDecoration(
                      color: Colors.black26,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text('+$collapsedCount',
                        style: const TextStyle(fontSize: 11, color: Colors.white)),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Color _bgColor() {
    final side = node.side;
    // 折叠徽章/完成态通过 doc 状态在 _EdgePainter 外由页面重建渲染；此处仅按侧配色。
    if (node.depth == 0) return Colors.indigo.shade400;
    const palette = [
      Color(0xFF4FC3F7), Color(0xFF81C784), Color(0xFFFFB74D),
      Color(0xFFE57373), Color(0xFFBA68C8), Color(0xFF4DB6AC),
    ];
    return palette[(node.depth + (side > 0 ? 0 : 3)) % palette.length];
  }
}

/// 贝塞尔边画笔（对齐上游 CurvedEdge 视觉：水平控制点 dx/2）。
class _EdgePainter extends CustomPainter {
  final LayoutResult layout;
  final Map<String, LayoutNode> nodeById;
  _EdgePainter({required this.layout, required this.nodeById});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    for (final e in layout.edges) {
      final a = nodeById[e.fromId];
      final b = nodeById[e.toId];
      if (a == null || b == null) continue;
      // 起点：父节点朝向子侧的中点；终点：子节点朝向父侧的中点。
      Offset start, end;
      if (b.side >= 0) {
        start = Offset(a.x + a.w, a.y + a.h / 2);
        end = Offset(b.x, b.y + b.h / 2);
      } else {
        start = Offset(a.x, a.y + a.h / 2);
        end = Offset(b.x + b.w, b.y + b.h / 2);
      }
      if (a.side == 0) {
        start = a.side == 0 && b.side >= 0
            ? Offset(a.x + a.w / 2, a.y + a.h / 2)
            : Offset(a.x + a.w / 2, a.y + a.h / 2);
        start = Offset(a.x + a.w / 2, a.y + a.h / 2);
      }
      final dx = (end.dx - start.dx).abs() / 2;
      final path = Path()
        ..moveTo(start.dx, start.dy)
        ..cubicTo(
          start.dx + (end.dx > start.dx ? dx : -dx), start.dy,
          end.dx - (end.dx > start.dx ? dx : -dx), end.dy,
          end.dx, end.dy,
        );
      paint.color = _parseHex(e.color) ?? const Color(0x889E9E9E);
      canvas.drawPath(path, paint);
    }
  }

  Color? _parseHex(String? hex) {
    if (hex == null || !hex.startsWith('#')) return null;
    final raw = hex.substring(1);
    if (raw.length == 6) {
      final v = int.tryParse(raw, radix: 16);
      return v == null ? null : Color(0xFF000000 | v);
    }
    return null;
  }

  @override
  bool shouldRepaint(covariant _EdgePainter oldDelegate) =>
      oldDelegate.layout != layout;
}
