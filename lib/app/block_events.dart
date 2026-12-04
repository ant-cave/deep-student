/// Chat V2 block model + block/session event reducer.
///
/// Mirrors upstream `src/features/chat/core/types/block.ts` (Block) and
/// `host/plugins/chat/src/events.ts` (EVENT_PHASE / EVENT_TYPE /
/// SESSION_EVENT_TYPE / BackendEvent payload), consumed via
/// `chat_v2_event_<sessionId>` emit-js frames.
library;

import 'dart:async';

/// Block phases (EVENT_PHASE).
const phaseStart = 'start';
const phaseChunk = 'chunk';
const phaseEnd = 'end';
const phaseError = 'error';

/// Session event types (SESSION_EVENT_TYPE) we consume.
const sessStreamStart = 'stream_start';
const sessStreamComplete = 'stream_complete';
const sessStreamError = 'stream_error';
const sessStreamCancelled = 'stream_cancelled';

/// One chat block (upstream Block): streaming content, tool chips, etc.
class ChatBlockState {
  final String blockId;
  String type; // thinking | content | rag | web_search | mcp_tool | ... | generic
  String status = 'pending'; // pending | running | success | error
  final StringBuffer content = StringBuffer();
  String? toolName;
  String? error;
  bool get isTextLike => type == 'content' || type == 'thinking';

  ChatBlockState(this.blockId, this.type, {this.toolName});
}

/// One message: user text or assistant block sequence.
class ChatMessageState {
  final String messageId;
  final bool isUser;
  final List<ChatBlockState> blocks = [];
  ChatMessageState(this.messageId, {required this.isUser});
}

/// Active chat session state.
class ChatSessionState {
  final String sessionId;
  final List<ChatMessageState> messages = [];
  String? streamStatus; // null | running | complete | error | cancelled
  ChatSessionState(this.sessionId);

  ChatMessageState? byId(String id) {
    for (final m in messages) {
      if (m.messageId == id) return m;
    }
    return null;
  }
}

/// Reduces block-level BackendEvent payloads into [ChatSessionState].
/// Pure state transitions — unit-testable without a socket.
class BlockEventReducer {
  final ChatSessionState session;

  /// Fired when any block content changed (for UI rebuild / autoscroll).
  final void Function()? onChanged;

  BlockEventReducer(this.session, {this.onChanged});

  ChatBlockState? _block(String? blockId, String type, {String? toolName}) {
    if (blockId == null) return null;
    for (final b in session.messages.last.blocks) {
      if (b.blockId == blockId) return b;
    }
    final b = ChatBlockState(blockId, type, toolName: toolName);
    session.messages.last.blocks.add(b);
    return b;
  }

  /// Apply a block event payload: {sequenceId, type, phase, blockId, chunk,
  /// result, error, blockType?, toolName?...}. Unknown types become generic
  /// chips (upstream `(string & {})` extensibility).
  void applyBlockEvent(Map<Object?, Object?> ev) {
    final type = ev['type'] as String? ?? 'generic';
    final phase = ev['phase'] as String? ?? '';
    final blockId = ev['blockId'] as String?;
    // Variant lifecycle + audit events carry no block UI.
    if (type == 'variant_start' || type == 'variant_end') return;

    // Assistant message container: last message must be assistant-side.
    if (session.messages.isEmpty || session.messages.last.isUser) {
      session.messages.add(ChatMessageState(blockId ?? 'asst-eof', isUser: false));
    }
    final block = _block(blockId, type, toolName: ev['toolName'] as String?);
    if (block == null) return;

    switch (phase) {
      case phaseStart:
        block.status = 'running';
      case phaseChunk:
        block.status = 'running';
        final chunk = ev['chunk'];
        if (chunk is String) block.content.write(chunk);
      case phaseEnd:
        block.status = 'success';
        // End frame may carry the full result (batched tail).
        final result = ev['result'];
        if (result is Map) {
          final content = result['content'];
          if (content is String && block.content.isEmpty) block.content.write(content);
          final toolOutput = result['toolOutput'];
          if (toolOutput != null) {
            block.content.clear();
            block.content.write(toolOutput.toString());
          }
        }
        final err = ev['error'];
        if (err is String && err.isNotEmpty) {
          block.status = 'error';
          block.error = err;
        }
      case phaseError:
        block.status = 'error';
        final err = ev['error'] ?? ev['message'];
        if (err != null) block.error = err.toString();
      default:
        break;
    }
    onChanged?.call();
  }

  /// Apply a session-level event: {eventType, messageId, ...}.
  /// Returns the eventType consumed.
  String? applySessionEvent(Map<Object?, Object?> ev) {
    final eventType = ev['eventType'] as String?;
    if (eventType == null) return null;
    switch (eventType) {
      case sessStreamStart:
        session.streamStatus = 'running';
      case sessStreamComplete:
        session.streamStatus = 'complete';
      case sessStreamError:
        session.streamStatus = 'error';
      case sessStreamCancelled:
        session.streamStatus = 'cancelled';
    }
    onChanged?.call();
    return eventType;
  }
}
