// workbench_model.dart — 工作台（移动端子集）数据模型 + 协议解析
// 协议出处（上游只读精读）:
// - contracts/ipc/L04-chat-session.json:
//   chat_v2_list_sessions(status?, groupId?, limit?, offset?) -> 会话数组
//   workspace_list_all(sessionId) -> WorkspaceInfo[]
//   workspace_get(sessionId, workspaceId) -> WorkspaceInfo | null
//   workspace_list_documents(sessionId, workspaceId) -> DocumentInfo[]
//   workspace_get_document(sessionId, workspaceId, documentId) -> string | null
// - $defs: WorkspaceInfo {id,name?,status,creator_session_id,created_at,updated_at}
//   DocumentInfo {id,doc_type,title,version,updated_by,updated_at}
// - 上游 UI: src/features/workbench/（7.4MB 桌面级窗口系统：windowStore/
//   tiling/snapZones/pointerEngine/WindowShell 等）——桌面级窗口管理不可移动化，
//   本模块只做移动端核心子集：文件工作区浏览 + 多文档切换（见 SPEC 缩水标注）。

class WorkbenchSession {
  final String id;
  final String? title;
  final String? mode;
  final String? updatedAt;

  const WorkbenchSession({
    required this.id,
    this.title,
    this.mode,
    this.updatedAt,
  });

  factory WorkbenchSession.fromJson(Object? j) {
    final m = (j as Map?)?.cast<String, Object?>() ?? const {};
    return WorkbenchSession(
      id: (m['id'] ?? '') as String,
      title: m['title'] as String?,
      mode: m['mode'] as String?,
      updatedAt: m['updated_at'] as String?,
    );
  }
}

class WorkspaceInfo {
  final String id;
  final String? name;
  final String status;
  final String creatorSessionId;
  final String createdAt;
  final String updatedAt;

  const WorkspaceInfo({
    required this.id,
    this.name,
    required this.status,
    required this.creatorSessionId,
    required this.createdAt,
    required this.updatedAt,
  });

  factory WorkspaceInfo.fromJson(Object? j) {
    final m = (j as Map?)?.cast<String, Object?>() ?? const {};
    return WorkspaceInfo(
      id: (m['id'] ?? '') as String,
      name: m['name'] as String?,
      status: (m['status'] ?? '') as String,
      creatorSessionId: (m['creator_session_id'] ?? '') as String,
      createdAt: (m['created_at'] ?? '') as String,
      updatedAt: (m['updated_at'] ?? '') as String,
    );
  }

  String get displayName =>
      (name == null || name!.isEmpty) ? '工作区 ${id.substring(0, id.length.clamp(0, 8))}' : name!;
}

class DocumentInfo {
  final String id;
  final String docType;
  final String title;
  final int version;
  final String updatedBy;
  final String updatedAt;

  const DocumentInfo({
    required this.id,
    required this.docType,
    required this.title,
    required this.version,
    required this.updatedBy,
    required this.updatedAt,
  });

  factory DocumentInfo.fromJson(Object? j) {
    final m = (j as Map?)?.cast<String, Object?>() ?? const {};
    return DocumentInfo(
      id: (m['id'] ?? '') as String,
      docType: (m['doc_type'] ?? '') as String,
      title: (m['title'] ?? '') as String,
      version: m['version'] is int ? m['version'] as int : 0,
      updatedBy: (m['updated_by'] ?? '') as String,
      updatedAt: (m['updated_at'] ?? '') as String,
    );
  }
}

/// 多文档切换器状态：当前打开的 doc 栈（LRU，上限 maxOpen）
class WorkbenchDocSwitcher {
  final int maxOpen;
  final List<String> _openIds = [];
  String? _activeId;

  WorkbenchDocSwitcher({this.maxOpen = 5});

  List<String> get openIds => List.unmodifiable(_openIds);
  String? get activeId => _activeId;

  void open(String docId) {
    _openIds.remove(docId);
    _openIds.insert(0, docId);
    if (_openIds.length > maxOpen) {
      _openIds.removeRange(maxOpen, _openIds.length);
    }
    _activeId = docId;
  }

  void activate(String docId) {
    if (_openIds.contains(docId)) {
      _openIds.remove(docId);
      _openIds.insert(0, docId);
      _activeId = docId;
    }
  }

  void close(String docId) {
    _openIds.remove(docId);
    if (_activeId == docId) {
      _activeId = _openIds.isEmpty ? null : _openIds.first;
    }
  }
}

List<WorkbenchSession> parseSessionList(Object? decoded) =>
    (decoded as List? ?? const []).map((e) => WorkbenchSession.fromJson(e)).toList();

List<WorkspaceInfo> parseWorkspaceList(Object? decoded) =>
    (decoded as List? ?? const []).map((e) => WorkspaceInfo.fromJson(e)).toList();

List<DocumentInfo> parseDocumentList(Object? decoded) =>
    (decoded as List? ?? const []).map((e) => DocumentInfo.fromJson(e)).toList();

WorkspaceInfo? parseWorkspace(Object? decoded) =>
    decoded is Map ? WorkspaceInfo.fromJson(decoded) : null;

String? parseDocumentContent(Object? decoded) =>
    decoded is String ? decoded : null;
