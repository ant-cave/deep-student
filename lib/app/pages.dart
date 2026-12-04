import 'package:flutter/material.dart';

import 'views.dart';
import '../protocol.dart';

/// Page implementations for the 8 shell views. Structure mirrors upstream;
/// content is filled in B2-B4. chat-v2 wires the live protocol client for a
/// real streaming round trip (A3 end-to-end evidence).
class ChatPage extends StatefulWidget {
  final DsProtocolClient? client;
  const ChatPage({super.key, this.client});

  @override
  State<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends State<ChatPage> {
  final _controller = TextEditingController();
  final _scroll = ScrollController();
  final List<_Msg> _messages = [];
  bool _streaming = false;

  void _send() {
    final text = _controller.text.trim();
    if (text.isEmpty || _streaming) return;
    _controller.clear();
    setState(() {
      _messages.add(_Msg(role: 'user', text: text));
      _messages.add(_Msg(role: 'assistant', text: ''));
      _streaming = true;
    });
    _runStream(text);
  }

  Future<void> _runStream(String text) async {
    final client = widget.client;
    final idx = _messages.length - 1;
    if (client == null) {
      setState(() {
        _messages[idx] = _Msg(role: 'assistant', text: '（未连接 Host）');
        _streaming = false;
      });
      return;
    }
    try {
      final (:result, :stream) = client.streamInvoke('chat_v2_send', {'message': text});
      final sub = stream.listen((chunk) {
        if (!mounted) return;
        setState(() {
          final cur = _messages[idx];
          _messages[idx] = _Msg(role: 'assistant', text: cur.text + chunk.toString());
        });
      });
      final res = await result;
      await sub.cancel();
      if (!mounted) return;
      setState(() {
        if ((_messages[idx].text.isEmpty)) {
          _messages[idx] = _Msg(
              role: 'assistant', text: res.ok ? '[无流式内容] ${res.json ?? ''}' : '错误: ${res.error}');
        }
        _streaming = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _messages[idx] = _Msg(role: 'assistant', text: '错误: $e');
        _streaming = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(children: [
      Expanded(
        child: _messages.isEmpty
            ? Center(
                child: Text('开始新的会话', style: TextStyle(color: scheme.onSurfaceVariant)))
            : ListView.builder(
                controller: _scroll,
                padding: const EdgeInsets.all(16),
                itemCount: _messages.length,
                itemBuilder: (context, i) {
                  final m = _messages[i];
                  return Align(
                    alignment: m.role == 'user' ? Alignment.centerRight : Alignment.centerLeft,
                    child: Container(
                      margin: const EdgeInsets.symmetric(vertical: 4),
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.8),
                      decoration: BoxDecoration(
                        color: m.role == 'user' ? scheme.primaryContainer : scheme.surfaceContainerLow,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Text(m.text.isEmpty && _streaming ? '…' : m.text),
                    ),
                  );
                },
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
                onSubmitted: (_) => _send(),
              ),
            ),
            const SizedBox(width: 8),
            IconButton.filled(
              onPressed: _streaming ? null : _send,
              icon: const Icon(Icons.arrow_upward),
            ),
          ]),
        ),
      ),
    ]);
  }
}

class _Msg {
  final String role;
  final String text;
  _Msg({required this.role, required this.text});
}

/// Placeholder page for views whose real content lands in B2-B4; mirrors the
/// upstream page skeleton (header handled by shell, scrollable body).
class PlaceholderPage extends StatelessWidget {
  final DsView view;
  const PlaceholderPage({super.key, required this.view});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(view.title,
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600, color: scheme.onSurface)),
          const SizedBox(height: 8),
          Text('页面内容在 B2-B4 实现', style: TextStyle(color: scheme.onSurfaceVariant)),
        ],
      ),
    );
  }
}

Widget buildPage(BuildContext context, DsView view, {DsProtocolClient? client}) {
  if (view == DsView.chatV2) return ChatPage(client: client);
  return PlaceholderPage(view: view);
}
