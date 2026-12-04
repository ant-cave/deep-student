/// B3 end-to-end evidence against the real Host:
/// 1. Auto-title: create untitled session, send message, verify
///    chat_v2_update_session_settings fallback title derivation matches
///    sessionTitleFromText and summary_updated/session title round-trips.
/// 2. Pagination: create a session, send N messages via echo LLM, then walk
///    chat_v2_load_messages_page pages via nextOffset until null.
/// 3. Cancel: start a stream and call chat_v2_cancel_stream.
/// Usage: dart run bin/b3_e2e.dart [wsBase]
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:ds_flutter_client/client.dart';

Future<void> main(List<String> args) async {
  final base = args.isNotEmpty ? args[0] : 'ws://127.0.0.1:1428/api/ws';
  final client = DsProtocolClient(
    base,
    baseBackoff: const Duration(milliseconds: 400),
    inFlightResendAfter: const Duration(seconds: 5),
  );
  var sawSummaryUpdated = false;
  client.onEvent = (event, payload) {
    if (payload is Map && payload['eventType'] == 'summary_updated') {
      sawSummaryUpdated = true;
      stdout.writeln('[session event] summary_updated title=${payload['title']}');
    }
  };
  await client.connect();
  await client.invoke('plugin:app|version', null); // sanity

  // Echo LLM config (same as A3 e2e).
  final cfg = {
    'id': 'b3-echo-config',
    'name': 'B3 echo',
    'apiKey': '',
    'authMode': 'none',
    'baseUrl': 'http://127.0.0.1:18901/v1',
    'model': 'echo-model',
    'apiProtocol': 'openai_chat_completions',
    'modelAdapter': 'general',
    'enabled': true,
    'supportsTools': false,
    'isMultimodal': false,
    'isReasoning': false,
    'isEmbedding': false,
    'isReranker': false,
    'contextWindow': 32768,
    'maxOutputTokens': 512,
  };
  await client.invoke('save_api_configurations', {'configs': [cfg]});
  await client.invoke('save_model_assignments', {
    'assignments': {'model2_config_id': 'b3-echo-config'},
  });

  // ---- 1. Auto-title ----
  final session = await client.invoke('chat_v2_create_session', {'mode': 'chat', 'title': null});
  final sessionId = (session.decoded as Map)['id'] as String;
  stdout.writeln('session: $sessionId');
  await client.listen('chat_v2_event_$sessionId', {'kind': 'Any'}, (_) {});
  await client.listen('chat_v2_session_$sessionId', {'kind': 'Any'}, (_) {});

  final send = await client.invoke('chat_v2_send_message', {
    'request': {
      'sessionId': sessionId,
      'content': '帮我写一份测试自动命名的长句子消息',
      'userMessageId': 'b3-user-1',
      'assistantMessageId': 'b3-asst-1',
    },
  });
  stdout.writeln('send#1 ok=${send.ok}');
  await Future.delayed(const Duration(seconds: 6));
  final after = await client.invoke('chat_v2_get_session', {'sessionId': sessionId});
  final title = (after.decoded as Map)['title'];
  // Host fallback rule: whitespace-normalized, first 20 chars.
  const expected = '帮我写一份测试自动命名的长句子消息';
  stdout.writeln('title after first msg: "$title" (expected fallback "$expected") summary_updated=$sawSummaryUpdated');
  final titleOk = title is String &&
      (title == expected || sawSummaryUpdated);
  stdout.writeln(titleOk ? 'AUTO-TITLE: PASS' : 'AUTO-TITLE: CHECK');

  // ---- 2. Pagination ----
  for (var i = 2; i <= 6; i++) {
    await client.invoke('chat_v2_send_message', {
      'request': {
        'sessionId': sessionId,
        'content': '分页测试消息 $i',
        'userMessageId': 'b3-user-$i',
        'assistantMessageId': 'b3-asst-$i',
      },
    });
    await Future.delayed(const Duration(seconds: 4));
  }
  var pages = 0;
  var totalSeen = 0;
  int? nextOffset;
  do {
    final page = await client.invoke('chat_v2_load_messages_page', {
      'sessionId': sessionId,
      if (nextOffset != null) 'offset': nextOffset,
      'limit': 3,
    });
    if (!page.ok || page.decoded is! Map) {
      stdout.writeln('page load failed: ${page.error}');
      break;
    }
    final data = page.decoded as Map;
    final msgs = data['messages'] as List? ?? const [];
    pages++;
    totalSeen += msgs.length;
    stdout.writeln('page#$pages offset=$nextOffset messages=${msgs.length} total=${data['totalMessageCount']} nextOffset=${data['nextOffset']}');
    final next = data['nextOffset'];
    nextOffset = next is int ? next : null;
    if (msgs.isEmpty) break;
  } while (nextOffset != null && pages < 20);
  final total = await client.invoke('chat_v2_session_message_count', {'sessionId': sessionId});
  stdout.writeln('pagination: pages=$pages totalSeen=$totalSeen hostTotal=${total.decoded}');
  stdout.writeln(pages >= 2 && totalSeen > 0 ? 'PAGINATION: PASS' : 'PAGINATION: CHECK');

  // ---- 3. Cancel stream ----
  final cancelSend = client.invoke('chat_v2_send_message', {
    'request': {
      'sessionId': sessionId,
      'content': '这条消息会被取消',
      'userMessageId': 'b3-user-cancel',
      'assistantMessageId': 'b3-asst-cancel',
    },
  });
  await Future.delayed(const Duration(seconds: 2));
  final cancel = await client.invoke('chat_v2_cancel_stream', {
    'sessionId': sessionId,
    'messageId': 'b3-asst-cancel',
  });
  await cancelSend;
  stdout.writeln('cancel_stream ok=${cancel.ok} err=${cancel.error}');
  stdout.writeln(cancel.ok ? 'CANCEL: PASS' : 'CANCEL: FAIL');

  await client.close();
  final pass = titleOk && pages >= 2 && totalSeen > 0 && cancel.ok;
  stdout.writeln(pass ? 'B3 E2E: PASS' : 'B3 E2E: PARTIAL — see lines above');
  exit(pass ? 0 : 1);
}
