/// Block event reducer unit tests (B2): chat_v2_event_<sid> payload parsing
/// per PROTOCOL_NOTES.md §8, aligned with upstream host/plugins/chat events.
library;

import 'package:flutter_test/flutter_test.dart';

import 'package:ds_flutter_client/app/block_events.dart';

void main() {
  group('B2 block event reducer', () {
    test('content chunks accumulate into one block, end finalizes', () {
      final s = ChatSessionState('sess1');
      final r = BlockEventReducer(s);
      r.applyBlockEvent({'sequenceId': 1, 'type': 'content', 'phase': 'start', 'blockId': 'blk1'});
      expect(s.messages.last.isUser, isFalse);
      r.applyBlockEvent({'sequenceId': 2, 'type': 'content', 'phase': 'chunk', 'blockId': 'blk1', 'chunk': '你好'});
      r.applyBlockEvent({'sequenceId': 3, 'type': 'content', 'phase': 'chunk', 'blockId': 'blk1', 'chunk': '，世界'});
      expect(s.messages.last.blocks.single.content.toString(), '你好，世界');
      expect(s.messages.last.blocks.single.status, 'running');
      r.applyBlockEvent({'sequenceId': 4, 'type': 'content', 'phase': 'end', 'blockId': 'blk1'});
      expect(s.messages.last.blocks.single.status, 'success');
    });

    test('thinking block then content block order preserved', () {
      final s = ChatSessionState('sess1');
      final r = BlockEventReducer(s);
      r.applyBlockEvent({'sequenceId': 1, 'type': 'thinking', 'phase': 'start', 'blockId': 'th1'});
      r.applyBlockEvent({'sequenceId': 2, 'type': 'thinking', 'phase': 'chunk', 'blockId': 'th1', 'chunk': '推理中'});
      r.applyBlockEvent({'sequenceId': 3, 'type': 'thinking', 'phase': 'end', 'blockId': 'th1'});
      r.applyBlockEvent({'sequenceId': 4, 'type': 'content', 'phase': 'start', 'blockId': 'c1'});
      r.applyBlockEvent({'sequenceId': 5, 'type': 'content', 'phase': 'chunk', 'blockId': 'c1', 'chunk': '答案'});
      r.applyBlockEvent({'sequenceId': 6, 'type': 'content', 'phase': 'end', 'blockId': 'c1'});
      expect(s.messages.last.blocks.map((b) => b.type).toList(), ['thinking', 'content']);
      expect(s.messages.last.blocks[0].content.toString(), '推理中');
      expect(s.messages.last.blocks[1].content.toString(), '答案');
    });

    test('end frame with result.content fills empty block (batched tail)', () {
      final s = ChatSessionState('sess1');
      final r = BlockEventReducer(s);
      r.applyBlockEvent({
        'sequenceId': 1, 'type': 'content', 'phase': 'end', 'blockId': 'b1',
        'result': {'content': '完整回复文本'},
      });
      expect(s.messages.last.blocks.single.content.toString(), '完整回复文本');
      expect(s.messages.last.blocks.single.status, 'success');
    });

    test('error phase marks block error with message', () {
      final s = ChatSessionState('sess1');
      final r = BlockEventReducer(s);
      r.applyBlockEvent({'sequenceId': 1, 'type': 'content', 'phase': 'start', 'blockId': 'b1'});
      r.applyBlockEvent({'sequenceId': 2, 'type': 'content', 'phase': 'error', 'blockId': 'b1', 'error': '模型超时'});
      final b = s.messages.last.blocks.single;
      expect(b.status, 'error');
      expect(b.error, '模型超时');
    });

    test('tool_call block carries toolName and toolOutput on end', () {
      final s = ChatSessionState('sess1');
      final r = BlockEventReducer(s);
      r.applyBlockEvent({'sequenceId': 1, 'type': 'tool_call', 'phase': 'start', 'blockId': 't1', 'toolName': 'web_search'});
      r.applyBlockEvent({
        'sequenceId': 2, 'type': 'tool_call', 'phase': 'end', 'blockId': 't1', 'toolName': 'web_search',
        'result': {'toolOutput': '搜索结果片段'},
      });
      final b = s.messages.last.blocks.single;
      expect(b.toolName, 'web_search');
      expect(b.content.toString(), '搜索结果片段');
    });

    test('unknown block type kept as generic (extensibility)', () {
      final s = ChatSessionState('sess1');
      final r = BlockEventReducer(s);
      r.applyBlockEvent({'sequenceId': 1, 'type': 'future_block_xyz', 'phase': 'start', 'blockId': 'x1'});
      expect(s.messages.last.blocks.single.type, 'future_block_xyz');
    });

    test('variant lifecycle events skipped (no UI)', () {
      final s = ChatSessionState('sess1');
      final r = BlockEventReducer(s);
      r.applyBlockEvent({'sequenceId': 1, 'type': 'variant_start', 'phase': 'start'});
      expect(s.messages, isEmpty);
    });

    test('session events: start→running, complete→complete', () {
      final s = ChatSessionState('sess1');
      final r = BlockEventReducer(s);
      expect(r.applySessionEvent({'eventType': 'stream_start', 'messageId': 'm1'}), 'stream_start');
      expect(s.streamStatus, 'running');
      expect(r.applySessionEvent({'eventType': 'stream_complete', 'messageId': 'm1'}), 'stream_complete');
      expect(s.streamStatus, 'complete');
    });

    test('session error/cancelled statuses', () {
      final s = ChatSessionState('sess1');
      final r = BlockEventReducer(s);
      r.applySessionEvent({'eventType': 'stream_error'});
      expect(s.streamStatus, 'error');
      r.applySessionEvent({'eventType': 'stream_cancelled'});
      expect(s.streamStatus, 'cancelled');
    });

    test('multiple user turns: user msg then assistant blocks append', () {
      final s = ChatSessionState('sess1');
      final user = ChatMessageState('u1', isUser: true)
        ..blocks.add(ChatBlockState('ub', 'content')..content.write('问题'));
      s.messages.add(user);
      final r = BlockEventReducer(s);
      r.applyBlockEvent({'sequenceId': 1, 'type': 'content', 'phase': 'chunk', 'blockId': 'a1', 'chunk': '答'});
      expect(s.messages.length, 2);
      expect(s.messages[0].isUser, isTrue);
      expect(s.messages[1].isUser, isFalse);
      expect(s.messages[1].blocks.single.content.toString(), '答');
    });
  });
}
