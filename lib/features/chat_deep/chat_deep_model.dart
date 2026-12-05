// chat_deep_model.dart — ChatV2 深度功能数据模型
// 协议出处（上游只读精读 contracts/ipc/L04-chat-session.json + src/features/chat/core/types/block.ts）：
// - chat_v2_search_content {query, limit?, dateFrom?, dateTo?, sessionIds?} → ContentSearchResult[]
//   ContentSearchResult{sessionId, sessionTitle, messageId, blockId, role, snippet, updatedAt}
// - chat_v2_search_sessions {query, limit?, includeArchived?} → ChatSession[]
// - chat_v2_stage_context_attachments {sessionId, items: AutoStageContextAttachmentInput[]}
//   AutoStageContextAttachmentInput{resourceId, sourceId, displayName}
//   → AutoStageContextAttachmentsResult{expectedItems, observedItems, coverageComplete, truncated, attachments[]}
//   AttachmentMeta{id, name, type, mimeType, size, previewUrl?, status}
// - block 结构：{id, type, status(pending|running|success|error), messageId, content?, toolName?, toolOutput?, error?}
import 'dart:convert';

/// ContentSearchResult（L04 $defs）
class ChatContentSearchResult {
  final String sessionId;
  final String? sessionTitle;
  final String messageId;
  final String blockId;
  final String role;
  final String snippet;
  final String updatedAt;
  ChatContentSearchResult({
    required this.sessionId,
    this.sessionTitle,
    required this.messageId,
    required this.blockId,
    required this.role,
    required this.snippet,
    required this.updatedAt,
  });

  factory ChatContentSearchResult.fromJson(Object? j) {
    final m = (j as Map?)?.cast<String, Object?>() ?? const {};
    return ChatContentSearchResult(
      sessionId: (m['sessionId'] ?? '') as String,
      sessionTitle: m['sessionTitle'] as String?,
      messageId: (m['messageId'] ?? '') as String,
      blockId: (m['blockId'] ?? '') as String,
      role: (m['role'] ?? '') as String,
      snippet: (m['snippet'] ?? '') as String,
      updatedAt: (m['updatedAt'] ?? '') as String,
    );
  }
}

List<ChatContentSearchResult> parseContentSearchResults(Object? j) => j is List
    ? j.map((e) => ChatContentSearchResult.fromJson(e)).toList()
    : <ChatContentSearchResult>[];

/// ChatSession（chat_v2_search_sessions / chat_v2_list_sessions 元素）
class ChatSessionSummary {
  final String id;
  final String? title;
  final String? updatedAt;
  final bool? archived;
  ChatSessionSummary({required this.id, this.title, this.updatedAt, this.archived});

  factory ChatSessionSummary.fromJson(Object? j) {
    final m = (j as Map?)?.cast<String, Object?>() ?? const {};
    return ChatSessionSummary(
      id: (m['id'] ?? '') as String,
      title: (m['title'] ?? m['name']) as String?,
      updatedAt: (m['updatedAt'] ?? m['updated_at']) as String?,
      archived: m['archived'] is bool ? m['archived'] as bool : null,
    );
  }
}

List<ChatSessionSummary> parseSessionList(Object? j) => j is List
    ? j.map((e) => ChatSessionSummary.fromJson(e)).toList()
    : <ChatSessionSummary>[];

/// 附件（L04 AttachmentMeta + AutoStage 结果）
class ChatAttachment {
  final String id;
  final String name;
  final String type;
  final String? mimeType;
  final int size;
  final String? status;
  final bool reused;
  ChatAttachment({
    required this.id,
    required this.name,
    required this.type,
    this.mimeType,
    required this.size,
    this.status,
    this.reused = false,
  });

  factory ChatAttachment.fromJson(Object? j) {
    final m = (j as Map?)?.cast<String, Object?>() ?? const {};
    return ChatAttachment(
      id: (m['id'] ?? m['resourceId'] ?? '') as String,
      name: (m['name'] ?? m['displayName'] ?? '') as String,
      type: (m['type'] ?? 'file') as String,
      mimeType: (m['mimeType'] ?? m['mediaType']) as String?,
      size: (m['size'] ?? m['sizeBytes'] ?? 0) as int,
      status: m['status'] as String?,
      reused: m['reused'] is bool ? m['reused'] as bool : false,
    );
  }
}

/// AutoStageContextAttachmentsResult（chat_v2_stage_context_attachments 结果）
class StageAttachmentsResult {
  final int expectedItems;
  final int observedItems;
  final bool coverageComplete;
  final bool truncated;
  final List<ChatAttachment> attachments;
  StageAttachmentsResult({
    required this.expectedItems,
    required this.observedItems,
    required this.coverageComplete,
    required this.truncated,
    required this.attachments,
  });

  factory StageAttachmentsResult.fromJson(Object? j) {
    final m = (j as Map?)?.cast<String, Object?>() ?? const {};
    return StageAttachmentsResult(
      expectedItems: (m['expectedItems'] ?? 0) as int,
      observedItems: (m['observedItems'] ?? 0) as int,
      coverageComplete: m['coverageComplete'] is bool ? m['coverageComplete'] as bool : true,
      truncated: m['truncated'] is bool ? m['truncated'] as bool : false,
      attachments: m['attachments'] is List
          ? (m['attachments'] as List)
              .map((e) => ChatAttachment.fromJson(e))
              .toList()
          : <ChatAttachment>[],
    );
  }
}

/// chat_v2_stage_context_attachments 入参（L04 AutoStageContextAttachmentInput）
Map<String, Object?> stageAttachmentsArgs({
  required String sessionId,
  required List<Map<String, String>> items, // {resourceId, sourceId, displayName}
}) =>
    {'sessionId': sessionId, 'items': items};

/// MessageBlock（对齐上游 block.ts；lib/app/block_events.dart 的渲染细节由此类型承接）
class ChatBlock {
  final String id;
  final String type; // thinking|content|tool_call|rag|memory|web_search|mcp_tool|image_gen|anki_cards|generic
  final String status; // pending|running|success|error
  final String? messageId;
  final String? content;
  final String? toolName;
  final String? toolOutput;
  final String? error;
  ChatBlock({
    required this.id,
    required this.type,
    required this.status,
    this.messageId,
    this.content,
    this.toolName,
    this.toolOutput,
    this.error,
  });

  factory ChatBlock.fromJson(Object? j) {
    final m = (j as Map?)?.cast<String, Object?>() ?? const {};
    return ChatBlock(
      id: (m['id'] ?? '') as String,
      type: (m['type'] ?? 'generic') as String,
      status: (m['status'] ?? 'pending') as String,
      messageId: m['messageId'] as String?,
      content: m['content'] as String?,
      toolName: m['toolName'] as String?,
      toolOutput: m['toolOutput'] as String?,
      error: m['error'] as String?,
    );
  }

  bool get isToolLike => switch (type) {
        'tool_call' ||
        'tool_call_preparing' ||
        'rag' ||
        'memory' ||
        'web_search' ||
        'academic_search' ||
        'mcp_tool' ||
        'image_gen' ||
        'anki_cards' =>
          true,
        _ => false,
      };
}

/// 工具调用展示块折叠文案（上游 ChatV2 chips 语义的 Dart 端）
String toolBlockLabel(ChatBlock b) => switch (b.type) {
      'tool_call' => '工具调用${b.toolName != null ? ' · ${b.toolName}' : ''}',
      'tool_call_preparing' => '准备调用${b.toolName != null ? ' · ${b.toolName}' : ''}',
      'rag' => '知识检索',
      'memory' => '记忆',
      'web_search' => '网络搜索',
      'academic_search' => '学术搜索',
      'mcp_tool' => 'MCP ${b.toolName ?? ''}',
      'image_gen' => '图片生成',
      'anki_cards' => 'Anki 制卡',
      _ => b.toolName ?? '工具调用',
    };

Map<String, Object?> decodeJsonObj(String json) =>
    (jsonDecode(json) as Map).cast<String, Object?>();
