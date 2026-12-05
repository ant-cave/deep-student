/// 思维导图 Host 命令链（对齐上游 mindmapApi.ts + mindmap-tools.ts）。
///
/// 上游两条链路：
/// 1. Tauri 直连 vfs_* 命令（桌面壳专用；WebUI 网关未注册，手机端不可直调）；
/// 2. 对话内嵌工具 builtin-mindmap_*（agent 主进程执行），回复以
///    `[思维导图:mv_xxx:标题]` 引用版本快照。
///
/// Flutter 侧策略：优先直调 `resource_read` / `mindmap_edit_nodes`，
/// 失败则回退为本地编辑 + 未同步标记。
library;

import 'dart:async';
import 'dart:convert';

import '../../client.dart';
import 'models.dart';

/// 从对话生成结果提取到的导图引用。
class MindmapRef {
  final String? mindmapId; // mm_xxx
  final String versionId; // mv_xxx
  final String title;
  const MindmapRef({this.mindmapId, required this.versionId, required this.title});

  @override
  String toString() => 'MindmapRef($mindmapId, $versionId, $title)';
}

/// 从 assistant 回复文本抽取 `[思维导图:mv_xxx:标题]` / `[思维导图:mv_xxx]`。
final RegExp _refPattern = RegExp(r'\[思维导图:(mv_[A-Za-z0-9]+)(?:#[^\]]*)?(?::([^\]]*))?\]');

MindmapRef? extractMindmapRef(String text) {
  for (final m in _refPattern.allMatches(text)) {
    final versionId = m.group(1)!;
    final title = (m.group(2) ?? '').trim();
    if (title.isNotEmpty) return MindmapRef(versionId: versionId, title: title);
  }
  for (final m in _refPattern.allMatches(text)) {
    return MindmapRef(versionId: m.group(1)!, title: '思维导图');
  }
  return null;
}

/// 从 chat 事件 payload（tool_call end 块）提取 mindmap 工具输出。
/// result.toolOutput 是 JSON 字符串或对象，含 id / versionId / mindmapId 等。
MindmapRef? extractRefFromToolEvent(Map<dynamic, dynamic> payload) {
  if ((payload['type'] != 'tool_call') ||
      (payload['phase'] != 'end' && payload['phase'] != null)) {
    return null;
  }
  final toolName = payload['toolName'];
  if (toolName is! String || !toolName.contains('mindmap')) return null;
  final result = payload['result'];
  Map<String, dynamic>? out;
  if (result is Map) {
    out = Map<String, dynamic>.from(result);
  } else if (result is String) {
    try {
      final decoded = jsonDecode(result);
      if (decoded is Map) out = Map<String, dynamic>.from(decoded);
    } catch (_) {}
  }
  if (out == null) return null;
  final inner = out['toolOutput'];
  Map<String, dynamic> data = out;
  if (inner is Map) {
    data = Map<String, dynamic>.from(inner);
  } else if (inner is String) {
    try {
      final d = jsonDecode(inner);
      if (d is Map) data = Map<String, dynamic>.from(d);
    } catch (_) {}
  }
  String? versionId;
  String? mindmapId;
  for (final e in data.entries) {
    final k = e.key.toLowerCase();
    final v = e.value;
    if ((k.contains('versionid') || k == 'version_id' || k == 'versionid') && v is String) {
      versionId = v;
    }
    if ((k == 'id' || k.contains('mindmapid')) && v is String && v.startsWith('mm_')) {
      mindmapId = v;
    }
  }
  if (versionId == null || !versionId.startsWith('mv_')) return null;
  final title = data['title'] is String ? data['title'] as String : '思维导图';
  return MindmapRef(mindmapId: mindmapId, versionId: versionId, title: title);
}

/// 命令链结果。
class MindmapApiResult<T> {
  final T? value;
  final String? error;
  final bool syncedToHost; // false = 仅本地
  bool get ok => error == null;
  const MindmapApiResult.ok(this.value, {this.syncedToHost = true}) : error = null;
  const MindmapApiResult.failure(this.error)
      : value = null,
        syncedToHost = false;
}

/// 思维导图命令链封装。
class MindmapApi {
  final DsProtocolClient client;
  MindmapApi(this.client);

  /// 通过 resource_read 读取导图内容（上游 learning-resource 工具同名 cmd）。
  /// 返回 MindMapDocument；内容可能直接是对象或 JSON 字符串。
  Future<MindmapApiResult<MindMapDocument>> loadContent(String refId) async {
    final res = await client.invoke('resource_read', {'id': refId});
    if (!res.ok) {
      return MindmapApiResult.failure(res.error ?? 'resource_read failed');
    }
    try {
      final decoded = res.decoded;
      if (decoded is Map) {
        // 常见包装：{content: ...} / {contentText} / 直接 document
        for (final key in const ['content', 'contentText', 'data', 'document']) {
          final v = decoded[key];
          if (v is Map) {
            return MindmapApiResult.ok(MindMapDocument.fromMap(Map.from(v)));
          }
          if (v is String && v.trim().startsWith('{')) {
            return MindmapApiResult.ok(MindMapDocument.parse(v));
          }
        }
        // 本身就是 document？
        if (decoded['root'] is Map) {
          return MindmapApiResult.ok(MindMapDocument.fromMap(Map.from(decoded)));
        }
      }
      return MindmapApiResult.failure('unexpected resource_read shape');
    } catch (e) {
      return MindmapApiResult.failure(e.toString());
    }
  }

  /// 细粒度节点编辑（上游 builtin-mindmap_edit_nodes 的 cmd 语义）。
  Future<MindmapApiResult<void>> editNodes(
      String mindmapId, List<Map<String, Object?>> operations) async {
    final res = await client
        .invoke('mindmap_edit_nodes', {'mindmap_id': mindmapId, 'operations': operations});
    if (!res.ok) {
      return MindmapApiResult.failure(res.error ?? 'mindmap_edit_nodes failed');
    }
    return const MindmapApiResult.ok(null);
  }

  /// 生成一段让 agent 建导图的对话指令并返回 sessionId。
  /// 上游命令链：chat_v2_send_message → agent 调 builtin-mindmap_create →
  /// 事件帧 tool_call(end) 带 toolOutput → 回复文本带 [思维导图:mv_xxx:标题]。
  Future<MindmapApiResult<String>> requestGeneration(String sessionId, String topic) async {
    final prompt = '请为我创建一个关于「$topic」的思维导图：一级分支 3-5 个，'
        '每个一级分支下 2-4 个二级节点，使用 builtin-mindmap_create 工具，'
        '并在回复中用 [思维导图:versionId:标题] 格式引用。';
    final res = await client.invoke('chat_v2_send_message', {
      'request': {
        'sessionId': sessionId,
        'content': prompt,
        'userMessageId': 'u_mm_${DateTime.now().millisecondsSinceEpoch}',
        'assistantMessageId': 'a_mm_${DateTime.now().millisecondsSinceEpoch}',
      }
    });
    if (!res.ok) {
      return MindmapApiResult.failure(res.error ?? 'chat_v2_send_message failed');
    }
    return MindmapApiResult.ok(sessionId);
  }

  /// 组装 mindmap_edit_nodes 的单个操作。
  static Map<String, Object?> addNodeOp(String parentId, String text, {int? index}) => {
        'type': 'add_node',
        'parent_id': parentId,
        'data': {'text': text},
        if (index != null) 'index': index,
      };

  static Map<String, Object?> updateNodeOp(String nodeId, Map<String, Object?> patch) =>
      {'type': 'update_node', 'node_id': nodeId, 'patch': patch};

  static Map<String, Object?> deleteNodeOp(String nodeId) =>
      {'type': 'delete_node', 'node_id': nodeId};
}
