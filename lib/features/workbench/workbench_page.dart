// workbench_page.dart — 工作台页（移动端子集：文件工作区浏览 + 多文档切换）
// 上游出处: src/features/workbench/（桌面级窗口系统）
// 协议: L04-chat-session.json workspace_*（见 workbench_model.dart 头注释）
// 缩水标注（桌面级功能不可移动化）：
// - 窗口系统（windowStore/tiling/snapZones/pointerEngine/WindowShell/快捷键/
//   俯瞰/切换器）→ 移动端单列文档流 + 底部 chip 切换器
// - 桌面小组件（DesktopAgendaWidget/AiBriefingWidget 等）→ 不做
// - agent 窗口编排（AgentControlCenter）→ 不做
import 'package:flutter/material.dart';

import '../../protocol.dart';
import 'workbench_model.dart';

class WorkbenchPage extends StatefulWidget {
  final DsProtocolClient? client;
  const WorkbenchPage({super.key, this.client});

  @override
  State<WorkbenchPage> createState() => _WorkbenchPageState();
}

class _WorkbenchPageState extends State<WorkbenchPage> {
  bool _loading = false;
  String? _error;
  List<WorkbenchSession> _sessions = [];
  WorkbenchSession? _selectedSession;
  List<WorkspaceInfo> _workspaces = [];
  WorkspaceInfo? _selectedWorkspace;
  List<DocumentInfo> _documents = [];
  final _switcher = WorkbenchDocSwitcher(maxOpen: 5);
  final Map<String, String> _docContent = {}; // docId -> text
  bool _docLoading = false;

  @override
  void initState() {
    super.initState();
    _loadSessions();
  }

  Future<void> _loadSessions() async {
    final c = widget.client;
    if (c == null) {
      setState(() => _error = '未连接 Host');
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    final res = await c.invoke('chat_v2_list_sessions', {'limit': 20});
    if (!mounted) return;
    if (!res.ok) {
      setState(() {
        _loading = false;
        _error = res.error ?? '会话列表加载失败';
      });
      return;
    }
    final sessions = parseSessionList(res.decoded);
    setState(() {
      _loading = false;
      _sessions = sessions;
      _selectedSession = null;
      _workspaces = [];
      _documents = [];
    });
  }

  Future<void> _selectSession(WorkbenchSession s) async {
    final c = widget.client;
    if (c == null) return;
    setState(() {
      _selectedSession = s;
      _workspaces = [];
      _documents = [];
      _selectedWorkspace = null;
    });
    final res = await c.invoke('workspace_list_all', {'sessionId': s.id});
    if (!mounted) return;
    setState(() {
      _workspaces = res.ok ? parseWorkspaceList(res.decoded) : [];
      if (!res.ok) _error = res.error;
    });
  }

  Future<void> _selectWorkspace(WorkspaceInfo w) async {
    final c = widget.client;
    if (c == null || _selectedSession == null) return;
    setState(() {
      _selectedWorkspace = w;
      _documents = [];
    });
    final res = await c.invoke('workspace_list_documents',
        {'sessionId': _selectedSession!.id, 'workspaceId': w.id});
    if (!mounted) return;
    setState(() {
      _documents = res.ok ? parseDocumentList(res.decoded) : [];
      if (!res.ok) _error = res.error;
    });
  }

  Future<void> _openDocument(DocumentInfo d) async {
    final c = widget.client;
    if (c == null || _selectedSession == null || _selectedWorkspace == null) return;
    setState(() => _docLoading = true);
    if (!_docContent.containsKey(d.id)) {
      final res = await c.invoke('workspace_get_document', {
        'sessionId': _selectedSession!.id,
        'workspaceId': _selectedWorkspace!.id,
        'documentId': d.id,
      });
      if (mounted) {
        _docContent[d.id] = res.ok ? (parseDocumentContent(res.decoded) ?? '（空文档）') : '加载失败: ${res.error}';
      }
    }
    _switcher.open(d.id);
    if (!mounted) return;
    setState(() => _docLoading = false);
  }

  void _activateDoc(String id) {
    setState(() => _switcher.activate(id));
  }

  void _closeDoc(String id) {
    setState(() => _switcher.close(id));
  }

  @override
  Widget build(BuildContext context) {
    final activeDoc = _switcher.activeId == null
        ? null
        : _documents.where((d) => d.id == _switcher.activeId).firstOrNull;
    return Scaffold(
      appBar: AppBar(
        title: const Text('工作台'),
        actions: [IconButton(onPressed: _loadSessions, icon: const Icon(Icons.refresh))],
      ),
      body: Column(children: [
        // 会话选择
        if (_sessions.isNotEmpty)
          SizedBox(
            height: 48,
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 8),
              itemCount: _sessions.length,
              itemBuilder: (_, i) {
                final s = _sessions[i];
                final sel = _selectedSession?.id == s.id;
                return Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
                  child: ChoiceChip(
                    label: Text((s.title ?? '会话 ${s.id.substring(0, s.id.length.clamp(0, 6))}'),
                        overflow: TextOverflow.ellipsis),
                    selected: sel,
                    onSelected: (_) => _selectSession(s),
                  ),
                );
              },
            ),
          ),
        // 工作区选择
        if (_workspaces.isNotEmpty)
          SizedBox(
            height: 44,
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 8),
              itemCount: _workspaces.length,
              itemBuilder: (_, i) {
                final w = _workspaces[i];
                final sel = _selectedWorkspace?.id == w.id;
                return Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
                  child: ChoiceChip(
                    label: Text(w.displayName, overflow: TextOverflow.ellipsis),
                    selected: sel,
                    onSelected: (_) => _selectWorkspace(w),
                  ),
                );
              },
            ),
          ),
        // 打开的文档 chip（多文档切换器）
        if (_switcher.openIds.isNotEmpty)
          SizedBox(
            height: 44,
            child: Row(children: [
              Expanded(
                child: ListView.builder(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  itemCount: _switcher.openIds.length,
                  itemBuilder: (_, i) {
                    final id = _switcher.openIds[i];
                    final doc = _documents.where((d) => d.id == id).firstOrNull;
                    final active = _switcher.activeId == id;
                    return Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
                      child: InputChip(
                        label: Text((doc?.title ?? id.substring(0, id.length.clamp(0, 6))),
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                                fontWeight: active ? FontWeight.bold : null)),
                        selected: active,
                        onPressed: () => _activateDoc(id),
                        onDeleted: () => _closeDoc(id),
                      ),
                    );
                  },
                ),
              ),
            ]),
          ),
        if (_error != null)
          Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Text('⚠ $_error', style: const TextStyle(color: Colors.red, fontSize: 12))),
        Expanded(
          child: _loading || _docLoading
              ? const Center(child: CircularProgressIndicator())
              : activeDoc != null
                  ? _buildDocView(activeDoc)
                  : _buildBrowser(),
        ),
      ]),
    );
  }

  Widget _buildBrowser() {
    if (_selectedWorkspace == null) {
      return Center(
          child: Text(_selectedSession == null ? '选择上方会话以浏览工作区' : '该会话暂无工作区'));
    }
    if (_documents.isEmpty) return const Center(child: Text('该工作区暂无文档'));
    return ListView.builder(
      itemCount: _documents.length,
      itemBuilder: (_, i) {
        final d = _documents[i];
        return ListTile(
          leading: Icon(_docIcon(d.docType)),
          title: Text(d.title, overflow: TextOverflow.ellipsis),
          subtitle: Text('${d.docType} · v${d.version} · ${d.updatedAt}',
              style: const TextStyle(fontSize: 11), overflow: TextOverflow.ellipsis),
          onTap: () => _openDocument(d),
        );
      },
    );
  }

  IconData _docIcon(String docType) => switch (docType) {
        'md' || 'markdown' => Icons.description,
        'json' => Icons.data_object,
        'code' => Icons.code,
        _ => Icons.insert_drive_file,
      };

  Widget _buildDocView(DocumentInfo d) {
    final content = _docContent[d.id] ?? '';
    return Padding(
      padding: const EdgeInsets.all(12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text(d.title, style: Theme.of(context).textTheme.titleMedium)),
          IconButton(
              onPressed: () => _closeDoc(d.id),
              icon: const Icon(Icons.close),
              tooltip: '关闭'),
        ]),
        Text('${d.docType} · v${d.version} · 更新者 ${d.updatedBy}',
            style: const TextStyle(fontSize: 11, color: Colors.grey)),
        const Divider(),
        Expanded(
          child: SingleChildScrollView(
            child: SelectableText(
              content.isEmpty ? '（空文档）' : content,
              style: const TextStyle(fontSize: 13, height: 1.5),
            ),
          ),
        ),
      ]),
    );
  }
}

extension _FirstOrNull<T> on Iterable<T> {
  T? get firstOrNull => isEmpty ? null : first;
}
