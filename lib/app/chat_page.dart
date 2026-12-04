/// Chat V2 page (B2): session list drawer + chat UI + block-based streaming
/// rendering. Consumes `chat_v2_event_<sid>` / `chat_v2_session_<sid>`
/// emit-js frames via DsProtocolClient (see PROTOCOL_NOTES.md §8).
library;

import 'package:flutter/material.dart';

import '../protocol.dart';
import 'block_events.dart';
import '../chat/events.dart';
import '../chat/session_title.dart';
import 'markdown_lite.dart';
import 'views.dart';

/// Sessions for the chat drawer list (upstream chat-v2 session sidebar).
class SessionEntry {
  final String id;
  final String title;
  final String updatedAt;
  SessionEntry(this.id, this.title, this.updatedAt);
}

class ChatPage extends StatefulWidget {
  final DsProtocolClient? client;
  const ChatPage({super.key, this.client});

  @override
  State<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends State<ChatPage> {
  final _controller = TextEditingController();
  final _scroll = ScrollController();
  final _sessionListScroll = ScrollController();

  ChatSessionState? _session;
  BlockEventReducer? _reducer;
  String? _activeEventChannel;
  String? _activeSessionChannel;
  final List<SessionEntry> _sessions = [];
  bool _sessionsLoading = false;
  /// Id of the in-flight assistant message (cancel_stream target).
  String? _streamingMessageId;
  /// Client-side fallback auto-title: fires once per session, only while
  /// the session still has no real title (upstream workshop.prefill +
  /// sessionTitleFromText rule; backend LLM summary overrides later via
  /// the summary_updated session event).
  bool _autoTitled = false;
  /// History pagination (chat_v2_load_messages_page nextOffset).
  int? _nextOffset;
  bool _loadingOlder = false;
  bool _reachedOldest = false;
  bool _sending = false;
  bool _historyDrawerOpen = false; // right-side sessions drawer (chatHeader)
  double _historyDrag = 0;
  bool _historyDragging = false;

  @override
  void initState() {
    super.initState();
    widget.client?.onEvent = _onEvent;
    _newSession();
    _refreshSessions();
  }

  @override
  void dispose() {
    _controller.dispose();
    _scroll.dispose();
    _sessionListScroll.dispose();
    super.dispose();
  }

  /// Sequence-aware pipeline (upstream handleBackendEventWithSequence):
  /// dedup / out-of-order buffering / gap flush before the reducer.
  final EventSequencer _sequencer = EventSequencer();

  void _onEvent(String event, Object? payload) {
    if (_session == null) return;
    if (_activeEventChannel != null && event == _activeEventChannel && payload is Map) {
      final ev = BackendEvent.tryParse(payload);
      if (ev != null) {
        _sequencer.handle(ev, (ordered) {
          _reducer?.applyBlockEvent(({
            ...payload as Map<Object?, Object?>,
            'sequenceId': ordered.sequenceId,
            'type': ordered.type,
            'phase': ordered.phase,
            if (ordered.blockId != null) 'blockId': ordered.blockId,
            if (ordered.chunk != null) 'chunk': ordered.chunk,
            if (ordered.error != null) 'error': ordered.error,
          }));
        });
      } else {
        _reducer?.applyBlockEvent(payload);
      }
    } else if (_activeSessionChannel != null &&
        event == _activeSessionChannel &&
        payload is Map) {
      final type = _reducer?.applySessionEvent(payload);
      // Backend auto-generated title (upstream sessionEventHandler
      // 'summary_updated'): refresh session list so the sidebar shows it.
      if (payload['eventType'] == 'summary_updated' && payload['title'] is String) {
        _refreshSessions();
      }
      if (type == sessStreamStart) _sequencer.reset(); // fresh sequence window per round
      if (type == sessStreamComplete) _sequencer.skipGapAndFlush((e) {}); // tail flush
      if (type == sessStreamComplete || type == sessStreamError || type == sessStreamCancelled) {
        _streamingMessageId = null;
        if (mounted) setState(() => _sending = false);
      }
    }
    if (mounted) setState(() {});
    _scrollToBottom();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scroll.hasClients) return;
      _scroll.animateTo(
        _scroll.position.maxScrollExtent,
        duration: const Duration(milliseconds: 120),
        curve: Curves.easeOut,
      );
    });
  }

  Future<void> _refreshSessions() async {
    final client = widget.client;
    if (client == null) return;
    setState(() => _sessionsLoading = true);
    final res = await client.invoke('chat_v2_list_sessions', {'status': null, 'limit': 50});
    if (res.ok && res.decoded is List) {
      _sessions
        ..clear()
        ..addAll((res.decoded! as List)
            .whereType<Map>()
            .map((m) => SessionEntry(
                  m['id'] as String? ?? '',
                  (m['title'] as String?) ?? '未命名会话',
                  m['updatedAt'] as String? ?? '',
                )));
    }
    if (mounted) setState(() => _sessionsLoading = false);
  }

  void _newSession() {
    final client = widget.client;
    final s = ChatSessionState('pending-${DateTime.now().millisecondsSinceEpoch}');
    setState(() {
      _session = s;
      _reducer = BlockEventReducer(s, onChanged: () {/* UI rebuild via setState in _onEvent */});
      _activeEventChannel = null;
      _activeSessionChannel = null;
      _sending = false;
    });
    // Create a real session when connected; register its event channels.
    if (client != null) {
      client.invoke('chat_v2_create_session', {'mode': 'chat', 'title': null}).then((res) {
        if (res.ok && res.decoded is Map) {
          final id = (res.decoded! as Map)['id'] as String?;
          if (id != null) {
            _attachSession(id);
            _refreshSessions();
          }
        }
      });
    }
  }

  Future<void> _attachSession(String sessionId) async {
    final client = widget.client;
    if (client == null) return;
    _activeEventChannel = 'chat_v2_event_$sessionId';
    _activeSessionChannel = 'chat_v2_session_$sessionId';
    final s = ChatSessionState(sessionId);
    setState(() {
      _session = s;
      _reducer = BlockEventReducer(s);
    });
    await client.listen(_activeEventChannel!, {'kind': 'Any'}, (p) => _onEvent(_activeEventChannel!, p));
    await client.listen(_activeSessionChannel!, {'kind': 'Any'}, (p) => _onEvent(_activeSessionChannel!, p));
    // Load history page 1 (tracks nextOffset for older-page loading).
    _nextOffset = null;
    _reachedOldest = false;
    final res = await client.invoke('chat_v2_load_messages_page', {'sessionId': sessionId});
    if (res.ok && res.decoded is Map) {
      _applyHistoryPage(s, res.decoded! as Map);
    }
  }

  Future<void> _openSession(SessionEntry entry) async {
    setState(() => _historyDrawerOpen = false);
    await _attachSession(entry.id);
  }

  /// chat_v2_cancel_stream (upstream stop button): aborts the in-flight
  /// stream; the backend emits stream_cancelled which clears _sending.
  Future<void> _cancelStream() async {
    final client = widget.client;
    final mid = _streamingMessageId;
    if (client == null || mid == null) return;
    await client.invoke('chat_v2_cancel_stream', {'sessionId': _session!.sessionId, 'messageId': mid});
  }

  /// Older history page on scroll-to-top (nextOffset from the last page).
  Future<void> _loadOlderMessages() async {
    final client = widget.client;
    final session = _session;
    if (client == null || session == null || _loadingOlder || _reachedOldest) return;
    if (_nextOffset == null) return;
    _loadingOlder = true;
    try {
      final res = await client.invoke('chat_v2_load_messages_page', {
        'sessionId': session.sessionId,
        'offset': _nextOffset,
        'limit': 20,
      });
      if (res.ok && res.decoded is Map) _applyHistoryPage(session, res.decoded! as Map, prepend: true);
    } finally {
      _loadingOlder = false;
    }
  }

  /// Apply a load_messages_page response. [prepend] for older pages.
  void _applyHistoryPage(ChatSessionState session, Map data, {bool prepend = false}) {
    final messages = data['messages'];
    final blocks = data['blocks'];
    if (messages is! List || blocks is! List) return;
    final next = data['nextOffset'];
    _nextOffset = next is int ? next : null;
    if (_nextOffset == null) _reachedOldest = true;
    final blockMap = <String, List<Map>>{};
    for (final b in blocks.whereType<Map>()) {
      blockMap.putIfAbsent(b['messageId'] as String? ?? '', () => []).add(b);
    }
    final parsed = <ChatMessageState>[];
    for (final m in messages.whereType<Map>()) {
      final msg = ChatMessageState(m['id'] as String? ?? '',
          isUser: (m['role'] as String? ?? 'assistant') == 'user');
      for (final b in blockMap[m['id']] ?? const <Map>[]) {
        final blk = ChatBlockState(b['id'] as String? ?? '', b['type'] as String? ?? 'generic');
        blk.status = b['status'] as String? ?? 'success';
        blk.content.write(b['content'] as String? ?? '');
        msg.blocks.add(blk);
      }
      parsed.add(msg);
    }
    setState(() {
      if (prepend) {
        session.messages.insertAll(0, parsed);
      } else {
        session.messages.addAll(parsed);
      }
    });
    if (!prepend) _scrollToBottom();
  }

  Future<void> _send() async {
    final text = _controller.text.trim();
    final client = widget.client;
    if (text.isEmpty || _sending || client == null || _session == null) return;
    _controller.clear();
    final sessionId = _session!.sessionId;
    if (sessionId.startsWith('pending-')) return; // session not ready yet
    setState(() {
      _session!.messages.add(ChatMessageState('user-${DateTime.now().millisecondsSinceEpoch}', isUser: true)
        ..blocks.add(ChatBlockState('user-block', 'content')..content.write(text)));
      _sending = true;
    });
    _scrollToBottom();
    final assistantId = 'asst-${DateTime.now().millisecondsSinceEpoch}';
    _streamingMessageId = assistantId;
    final res = await client.invoke('chat_v2_send_message', {
      'request': {
        'sessionId': sessionId,
        'content': text,
        'userMessageId': 'u-$assistantId',
        'assistantMessageId': assistantId,
      },
    });
    if (!res.ok) _streamingMessageId = null;
    // Client-side fallback auto-title (upstream: session named after the first
    // user message via sessionTitleFromText; the host LLM summary updates it
    // later through summary_updated). Only when no title arrived yet.
    if (res.ok && !_autoTitled) {
      _autoTitled = true;
      final title = sessionTitleFromText(text);
      if (title != null) {
        client.invoke('chat_v2_update_session_settings',
            {'sessionId': sessionId, 'settings': {'title': title}});
        _refreshSessions();
      }
    }
    if (!res.ok && mounted) {
      setState(() {
        _sending = false;
        _session?.messages.add(ChatMessageState('err-$assistantId', isUser: false)
          ..blocks.add(ChatBlockState('err-block', 'generic')
            ..status = 'error'
            ..error = res.error ?? '发送失败'));
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Stack(children: [
      _buildChatColumn(context, scheme),
      _buildHistoryDrawer(context, scheme),
    ]);
  }

  // ------------------------------------------------------------------ chat

  Widget _buildChatColumn(BuildContext context, ColorScheme scheme) {
    final session = _session;
    return Column(children: [
      // Chat header (upstream chatHeader: sessions drawer button left, title).
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: Row(children: [
          IconButton(
            icon: const Icon(Icons.history),
            tooltip: '会话列表',
            onPressed: () => setState(() => _historyDrawerOpen = true),
          ),
          Expanded(
            child: Text(
              session?.sessionId.startsWith('pending-') == true ? '新会话' : '会话',
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
              overflow: TextOverflow.ellipsis,
            ),
          ),
          if (_sending)
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: SizedBox(
                width: 16, height: 16,
                child: CircularProgressIndicator(strokeWidth: 2, color: scheme.primary),
              ),
            ),
          IconButton(
            icon: const Icon(Icons.add_comment_outlined),
            tooltip: '新建会话',
            onPressed: _sending ? null : _newSession,
          ),
        ]),
      ),
      Divider(height: 1, color: scheme.outlineVariant.withValues(alpha: 0.4)),
      Expanded(
        child: session == null || session.messages.isEmpty
            ? Center(child: Text('开始新的会话', style: TextStyle(color: scheme.onSurfaceVariant)))
            : NotificationListener<ScrollNotification>(
                onNotification: (n) {
                  // Pull-to-load-older: near the top fetches the previous page.
                  if (n.metrics.pixels < 60 && n is ScrollEndNotification) {
                    _loadOlderMessages();
                  }
                  return false;
                },
                child: Stack(children: [
                  ListView.builder(
                    controller: _scroll,
                    padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
                    itemCount: session.messages.length + (_loadingOlder ? 1 : 0),
                    itemBuilder: (context, i) {
                      if (_loadingOlder && i == 0) {
                        return const Padding(
                          padding: EdgeInsets.all(12),
                          child: Center(child: SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))),
                        );
                      }
                      final idx = _loadingOlder ? i - 1 : i;
                      return _MessageView(
                        message: session.messages[idx],
                        streaming: _sending && idx == session.messages.length - 1,
                      );
                    },
                  ),
                ]),
              ),
      ),
      SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
          child: Row(children: [
            Expanded(
              child: TextField(
                controller: _controller,
                minLines: 1,
                maxLines: 5,
                textInputAction: TextInputAction.send,
                onSubmitted: (_) => _send(),
                decoration: InputDecoration(
                  hintText: '输入消息…',
                  isDense: true,
                  filled: true,
                  fillColor: scheme.surfaceContainerLow,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(24),
                    borderSide: BorderSide.none,
                  ),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                ),
              ),
            ),
            const SizedBox(width: 8),
            _sending
                ? IconButton.filledTonal(
                    onPressed: _cancelStream,
                    tooltip: '停止生成',
                    icon: const Icon(Icons.stop),
                  )
                : IconButton.filled(
                    onPressed: _send,
                    icon: const Icon(Icons.arrow_upward),
                  ),
          ]),
        ),
      ),
    ]);
  }

  // ------------------------------------------------------- history drawer

  Widget _buildHistoryDrawer(BuildContext context, ColorScheme scheme) {
    final w = MediaQuery.sizeOf(context).width;
    final dw = (w * 0.78).clamp(280.0, w);
    final progress = _historyDragging ? _historyDrag : (_historyDrawerOpen ? 1.0 : 0.0);
    return IgnorePointer(
      ignoring: progress == 0,
      child: Stack(children: [
        Opacity(
          opacity: progress * 0.45,
          child: Container(color: Colors.black),
        ),
        Transform.translate(
          offset: Offset(-dw + dw * progress, 0),
          child: SizedBox(
            width: dw,
            height: double.infinity,
            child: Material(
              color: scheme.surfaceContainerLow,
              child: SafeArea(
                child: Column(children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
                    child: Row(children: [
                      const Expanded(
                        child: Text('会话列表', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
                      ),
                      IconButton(
                        icon: const Icon(Icons.add),
                        tooltip: '新建会话',
                        onPressed: () { _newSession(); setState(() => _historyDrawerOpen = false); },
                      ),
                      IconButton(
                        icon: const Icon(Icons.close),
                        onPressed: () => setState(() => _historyDrawerOpen = false),
                      ),
                    ]),
                  ),
                  const Divider(height: 1),
                  Expanded(
                    child: _sessionsLoading && _sessions.isEmpty
                        ? const Center(child: CircularProgressIndicator())
                        : _sessions.isEmpty
                            ? Center(child: Text('暂无历史会话', style: TextStyle(color: scheme.onSurfaceVariant)))
                            : ListView.builder(
                                controller: _sessionListScroll,
                                itemCount: _sessions.length,
                                itemBuilder: (context, i) {
                                  final s = _sessions[i];
                                  final active = s.id == _session?.sessionId;
                                  return ListTile(
                                    selected: active,
                                    selectedTileColor: scheme.primary.withValues(alpha: 0.10),
                                    leading: Icon(Icons.chat_bubble_outline,
                                        size: 20, color: active ? scheme.primary : scheme.onSurfaceVariant),
                                    title: Text(s.title, maxLines: 1, overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(fontSize: 14)),
                                    onTap: () => _openSession(s),
                                  );
                                },
                              ),
                  ),
                ]),
              ),
            ),
          ),
        ),
      ]),
    );
  }
}

/// Message row: user bubble right, assistant blocks left (thinking collapsed
/// chip, content markdown, tool/rag/search chips), per upstream Chat V2.
class _MessageView extends StatelessWidget {
  final ChatMessageState message;
  final bool streaming;

  const _MessageView({required this.message, required this.streaming});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final width = MediaQuery.sizeOf(context).width;
    if (message.isUser) {
      final text = message.blocks.isEmpty ? '' : message.blocks.first.content.toString();
      return Align(
        alignment: Alignment.centerRight,
        child: Container(
          margin: const EdgeInsets.symmetric(vertical: 4),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          constraints: BoxConstraints(maxWidth: width * 0.8),
          decoration: BoxDecoration(
            color: scheme.primaryContainer,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Text(text, style: TextStyle(color: scheme.onPrimaryContainer, fontSize: 15)),
        ),
      );
    }
    // Assistant: vertical block stack.
    final children = <Widget>[];
    for (final block in message.blocks) {
      if (block.isTextLike) {
        if (block.type == 'thinking') {
          children.add(_ThinkingChip(block: block, scheme: scheme));
        } else {
          children.add(
            Container(
              margin: const EdgeInsets.symmetric(vertical: 2),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: renderMarkdown(
                  block.content.toString(),
                  TextStyle(fontSize: 15, color: scheme.onSurface, height: 1.5),
                  scheme,
                ),
              ),
            ),
          );
        }
      } else {
        children.add(_ToolChip(block: block, scheme: scheme));
      }
    }
    if (children.isEmpty && streaming) {
      children.add(Text('…', style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 15)));
    }
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 4),
        constraints: BoxConstraints(maxWidth: width * 0.88),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: children),
      ),
    );
  }
}

/// Thinking block: collapsed chip with spinner while running, tap to expand.
class _ThinkingChip extends StatefulWidget {
  final ChatBlockState block;
  final ColorScheme scheme;

  const _ThinkingChip({required this.block, required this.scheme});

  @override
  State<_ThinkingChip> createState() => _ThinkingChipState();
}

class _ThinkingChipState extends State<_ThinkingChip> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final scheme = widget.scheme;
    final running = widget.block.status == 'running';
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: () => setState(() => _expanded = !_expanded),
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 2),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: scheme.surfaceContainerHigh,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(mainAxisSize: MainAxisSize.min, children: [
            if (running)
              SizedBox(width: 12, height: 12,
                  child: CircularProgressIndicator(strokeWidth: 1.6, color: scheme.primary))
            else
              Icon(Icons.psychology_outlined, size: 14, color: scheme.onSurfaceVariant),
            const SizedBox(width: 6),
            Text(running ? '思考中…' : '已深度思考',
                style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant)),
            Icon(_expanded ? Icons.expand_less : Icons.expand_more,
                size: 16, color: scheme.onSurfaceVariant),
          ]),
          if (_expanded)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                widget.block.content.toString(),
                style: TextStyle(fontSize: 12.5, color: scheme.onSurfaceVariant, height: 1.4),
              ),
            ),
        ]),
      ),
    );
  }
}

/// Tool / RAG / search / generic block chip.
class _ToolChip extends StatelessWidget {
  final ChatBlockState block;
  final ColorScheme scheme;

  const _ToolChip({required this.block, required this.scheme});

  (IconData, String) get _visual => switch (block.type) {
        'rag' || 'multimodal_rag' || 'memory' || 'graph' => (Icons.auto_stories_outlined, '知识检索'),
        'web_search' || 'academic_search' => (Icons.travel_explore, '网络搜索'),
        'mcp_tool' => (Icons.handyman_outlined, block.toolName ?? '工具调用'),
        'image_gen' => (Icons.image_outlined, '图片生成'),
        'anki_cards' => (Icons.style_outlined, '生成卡片'),
        'todo_list' => (Icons.checklist, '待办'),
        'ask_user' => (Icons.help_outline, '向你提问'),
        'tool_call' => (Icons.handyman_outlined, block.toolName ?? '工具调用'),
        'tool_call_preparing' => (Icons.more_horiz, '准备调用'),
        _ => (Icons.extension_outlined, block.toolName ?? block.type),
      };

  @override
  Widget build(BuildContext context) {
    final (icon, label) = _visual;
    final running = block.status == 'running';
    final error = block.status == 'error';
    final color = error ? scheme.error : (running ? scheme.primary : scheme.onSurfaceVariant);
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 2),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (running)
          SizedBox(width: 12, height: 12, child: CircularProgressIndicator(strokeWidth: 1.6, color: color))
        else
          Icon(icon, size: 14, color: color),
        const SizedBox(width: 6),
        Text(error ? '$label（出错）' : label, style: TextStyle(fontSize: 12, color: color)),
      ]),
    );
  }
}
