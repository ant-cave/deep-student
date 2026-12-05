import 'package:flutter_test/flutter_test.dart';

import 'package:ds_flutter_client/features/chat_deep/chat_deep_model.dart';

void main() {
  group('ContentSearchResult（L04 defs）', () {
    test('全字段解析', () {
      final r = ChatContentSearchResult.fromJson({
        'sessionId': 's1', 'sessionTitle': '高数讨论', 'messageId': 'm1',
        'blockId': 'b1', 'role': 'assistant', 'snippet': '泰勒展开…', 'updatedAt': '2026-12-05',
      });
      expect(r.sessionTitle, '高数讨论');
      expect(r.role, 'assistant');
      expect(r.snippet, '泰勒展开…');
    });

    test('parseContentSearchResults 列表/空', () {
      expect(parseContentSearchResults([
        {'sessionId': 'a', 'messageId': 'm', 'blockId': 'b', 'role': 'user', 'snippet': 'x', 'updatedAt': ''},
      ]).length, 1);
      expect(parseContentSearchResults(null).isEmpty, true);
    });
  });

  group('ChatSession（search_sessions 元素）', () {
    test('title/updatedAt/archived', () {
      final s = ChatSessionSummary.fromJson(
          {'id': 's1', 'title': '英语单词', 'updatedAt': '2026-12-04', 'archived': true});
      expect(s.title, '英语单词');
      expect(s.archived, true);
    });

    test('parseSessionList', () {
      expect(parseSessionList([
        {'id': 'x', 'name': '无名标题'}, // name 兜底
      ]).first.title, '无名标题');
    });
  });

  group('附件（L04 AttachmentMeta / AutoStage）', () {
    test('ChatAttachment 从 AttachmentMeta 形态解析', () {
      final a = ChatAttachment.fromJson({
        'id': 'att1', 'name': '讲义.pdf', 'type': 'file', 'mimeType': 'application/pdf',
        'size': 1024, 'status': 'ready',
      });
      expect(a.name, '讲义.pdf');
      expect(a.size, 1024);
      expect(a.status, 'ready');
    });

    test('ChatAttachment 从 AutoStaged 形态解析（sizeBytes/mediaType/reused）', () {
      final a = ChatAttachment.fromJson({
        'resourceId': 'res1', 'displayName': '笔记.md', 'mediaType': 'text/markdown',
        'sizeBytes': 256, 'reused': true,
      });
      expect(a.name, '笔记.md');
      expect(a.mimeType, 'text/markdown');
      expect(a.reused, true);
    });

    test('StageAttachmentsResult 覆盖度', () {
      final r = StageAttachmentsResult.fromJson({
        'expectedItems': 3, 'observedItems': 2, 'coverageComplete': false, 'truncated': true,
        'attachments': [
          {'resourceId': 'r1', 'displayName': 'a', 'sizeBytes': 1},
        ],
      });
      expect(r.coverageComplete, false);
      expect(r.truncated, true);
      expect(r.attachments.length, 1);
    });

    test('stageAttachmentsArgs 形态', () {
      final a = stageAttachmentsArgs(sessionId: 's1', items: [
        {'resourceId': 'r1', 'sourceId': 'src1', 'displayName': 'x.pdf'},
      ]);
      expect(a['sessionId'], 's1');
      expect((a['items'] as List).first['sourceId'], 'src1');
    });
  });

  group('工具块（block.ts 语义）', () {
    test('isToolLike 分类', () {
      ChatBlock b(String type) => ChatBlock(id: 'b', type: type, status: 'success');
      expect(b('tool_call').isToolLike, true);
      expect(b('rag').isToolLike, true);
      expect(b('web_search').isToolLike, true);
      expect(b('content').isToolLike, false);
      expect(b('thinking').isToolLike, false);
    });

    test('toolBlockLabel 折叠文案', () {
      ChatBlock b(String type, {String? tool}) =>
          ChatBlock(id: 'b', type: type, status: 'success', toolName: tool);
      expect(toolBlockLabel(b('tool_call', tool: 'fsrs_review')), '工具调用 · fsrs_review');
      expect(toolBlockLabel(b('rag')), '知识检索');
      expect(toolBlockLabel(b('mcp_tool', tool: 'search')), 'MCP search');
      expect(toolBlockLabel(b('anki_cards')), 'Anki 制卡');
    });

    test('ChatBlock.fromJson 解析 toolOutput/error', () {
      final b = ChatBlock.fromJson({
        'id': 'b1', 'type': 'tool_call', 'status': 'error', 'messageId': 'm1',
        'toolName': 'mindmap_generate', 'toolOutput': '{"x":1}', 'error': 'timeout',
      });
      expect(b.status, 'error');
      expect(b.toolOutput, '{"x":1}');
      expect(b.error, 'timeout');
    });
  });
}
