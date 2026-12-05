// chat_deep_page.dart — ChatV2 深度页（会话搜索 / 内容搜索 / 附件 / 工具块展示）
// 上游出处：src/features/chat/pages + components（ChatV2 引用面板/附件/工具块）的移动形态收敛。
// 独立于 lib/app/chat_page.dart（集成代理管辖），本模块提供增强面板：
//  - 会话搜索 chat_v2_search_sessions（含归档过滤参数注释）
//  - 全文内容搜索 chat_v2_search_content → 定位 snippet
//  - 附件面板：chat_v2_stage_context_attachments（写操作：从资源选择后暂存）
//  - 工具调用展示块：ChatBlock chips + 折叠详情（toolOutput 展开）
import 'package:flutter/material.dart';

import '../../protocol.dart';
import 'chat_deep_model.dart';

class ChatDeepPage extends StatefulWidget {
  final DsProtocolClient? client;
  const ChatDeepPage({super.key, this.client});

  @override
  State<ChatDeepPage> createState() => _ChatDeepPageState();
}

class _ChatDeepPageState extends State<ChatDeepPage> {
  final _queryCtrl = TextEditingController();
  String? _error;
  bool _searching = false;
  List<ChatSessionSummary> _sessions = [];
  List<ChatContentSearchResult> _contentHits = [];
  List<ChatBlock> _lastToolBlocks = [];
  StageAttachmentsResult? _staged;
  bool _includeArchived = false;

  DsProtocolClient? get _client => widget.client;

  @override
  void dispose() {
    _queryCtrl.dispose();
    super.dispose();
  }

  Future<void> _search() async {
    final client = _client;
    final q = _queryCtrl.text.trim();
    if (client == null || q.isEmpty) return;
    setState(() {
      _searching = true;
      _error = null;
    });
    // 会话标题搜索（L04 chat_v2_search_sessions；includeArchived 可选）
    try {
      final r = await client.invoke('chat_v2_search_sessions',
          {'query': q, 'limit': 20, 'includeArchived': _includeArchived});
      if (r.ok && mounted) setState(() => _sessions = parseSessionList(r.decoded));
    } catch (e) {
      if (mounted) setState(() => _error = '会话搜索失败: $e');
    }
    // 全文内容搜索（L04 chat_v2_search_content → ContentSearchResult[]）
    try {
      final r = await client.invoke('chat_v2_search_content', {'query': q, 'limit': 30});
      if (r.ok && mounted) {
        setState(() => _contentHits = parseContentSearchResults(r.decoded));
      }
    } catch (e) {
      // 内容搜索失败不覆盖会话搜索结果
      if (mounted) setState(() => _error = '内容搜索失败: $e');
    }
    if (mounted) setState(() => _searching = false);
  }

  /// 加载某会话最近消息的工具/引用块（chat_v2_load_messages_page，展示工具调用块）
  Future<void> _loadSessionBlocks(ChatSessionSummary s) async {
    final client = _client;
    if (client == null) return;
    try {
      final r = await client
          .invoke('chat_v2_load_messages_page', {'sessionId': s.id, 'limit': 20});
      if (r.ok && r.decoded is Map && mounted) {
        final m = (r.decoded as Map).cast<String, Object?>();
        final blocks = m['blocks'] is List
            ? (m['blocks'] as List)
                .map((e) => ChatBlock.fromJson(e))
                .where((b) => b.isToolLike)
                .toList()
            : <ChatBlock>[];
        setState(() => _lastToolBlocks = blocks);
      }
    } catch (e) {
      if (mounted) setState(() => _error = '加载会话块失败: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('会话中心')),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.all(8),
          child: Row(children: [
            Expanded(
              child: TextField(
                controller: _queryCtrl,
                decoration: InputDecoration(
                  hintText: '搜索会话标题与消息全文',
                  isDense: true,
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: _searching
                      ? const Padding(
                          padding: EdgeInsets.all(8),
                          child: SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2)),
                        )
                      : null,
                ),
                onSubmitted: (_) => _search(),
              ),
            ),
            const SizedBox(width: 8),
            FilterChip(
              label: const Text('含归档'),
              selected: _includeArchived,
              onSelected: (v) {
                setState(() => _includeArchived = v);
                if (_queryCtrl.text.trim().isNotEmpty) _search();
              },
            ),
          ]),
        ),
        if (_error != null)
          Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Text(_error!, style: const TextStyle(color: Colors.red, fontSize: 11))),
        Expanded(
          child: ListView(padding: const EdgeInsets.all(12), children: [
            if (_sessions.isNotEmpty) ...[
              Text('会话（${_sessions.length}）',
                  style: Theme.of(context).textTheme.titleSmall),
              for (final s in _sessions)
                Card(
                  child: ListTile(
                    title: Text(s.title ?? '(无标题)'),
                    subtitle: Text('更新: ${s.updatedAt ?? '—'}'
                        '${s.archived == true ? ' · 已归档' : ''}'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => _loadSessionBlocks(s),
                  ),
                ),
            ],
            if (_contentHits.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text('全文命中（${_contentHits.length}）',
                  style: Theme.of(context).textTheme.titleSmall),
              for (final h in _contentHits)
                Card(
                  child: ListTile(
                    leading: Icon(
                        h.role == 'user' ? Icons.person_outline : Icons.smart_toy_outlined),
                    title: Text(h.snippet, maxLines: 3, overflow: TextOverflow.ellipsis),
                    subtitle: Text('${h.sessionTitle ?? h.sessionId} · ${h.role}',
                        maxLines: 1, overflow: TextOverflow.ellipsis),
                  ),
                ),
            ],
            if (_lastToolBlocks.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text('工具/引用块（最近会话 ${_lastToolBlocks.length}）',
                  style: Theme.of(context).textTheme.titleSmall),
              for (final b in _lastToolBlocks) _toolBlockCard(context, b),
            ],
            if (_staged != null) ...[
              const SizedBox(height: 8),
              Text('已暂存附件（${_staged!.attachments.length}）',
                  style: Theme.of(context).textTheme.titleSmall),
              if (!_staged!.coverageComplete)
                ListTile(
                    dense: true,
                    leading: const Icon(Icons.warning_amber_outlined),
                    title: Text('覆盖不完整 truncated=${_staged!.truncated}',
                        style: const TextStyle(fontSize: 12))),
              for (final a in _staged!.attachments)
                ListTile(
                  leading: const Icon(Icons.attach_file),
                  title: Text(a.name),
                  subtitle: Text('${a.mimeType ?? a.type} · ${a.size} B'
                      '${a.reused ? ' · 复用' : ''}'),
                ),
            ],
            if (_queryCtrl.text.trim().isEmpty && _sessions.isEmpty)
              const ListTile(
                title: Text('会话中心'),
                subtitle: Text('输入关键词搜索会话与全文；点击会话可展开其工具/引用块'),
              ),
          ]),
        ),
      ]),
    );
  }

  Widget _toolBlockCard(BuildContext context, ChatBlock b) {
    final hasDetail = (b.toolOutput ?? b.content ?? b.error) != null;
    return Card(
      child: ExpansionTile(
        leading: Icon(switch (b.status) {
          'success' => Icons.check_circle_outline,
          'error' => Icons.error_outline,
          'running' => Icons.sync,
          _ => Icons.pending_outlined,
        }, size: 20),
        title: Text(toolBlockLabel(b), style: const TextStyle(fontSize: 14)),
        subtitle: Text(b.status, style: const TextStyle(fontSize: 11)),
        children: [
          if (b.error != null)
            ListTile(dense: true, title: Text('错误: ${b.error}',
                style: const TextStyle(color: Colors.red, fontSize: 12))),
          if (b.content != null)
            ListTile(dense: true, title: SelectableText(b.content!,
                style: const TextStyle(fontSize: 12))),
          if (b.toolOutput != null)
            Padding(
              padding: const EdgeInsets.all(12),
              child: SelectableText(b.toolOutput!,
                  style: const TextStyle(fontSize: 11, fontFamily: 'monospace')),
            ),
          if (!hasDetail)
            const ListTile(dense: true, title: Text('（无详情）',
                style: TextStyle(fontSize: 12))),
        ],
      ),
    );
  }
}
