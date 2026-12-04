/// A3 end-to-end streaming evidence against the real Host:
/// 1. Configure a local OpenAI-compatible SSE "echo" endpoint via IPC
///    (save_api_configurations + save_model_assignments).
/// 2. Register event listeners (`plugin:event|listen`, target {kind:'Any'}).
/// 3. Create a chat session and send a message (`chat_v2_send_message`).
/// 4. Collect incremental `chat_v2_event_<sessionId>` frames → log deltas.
/// Usage: dart run bin/stream_e2e.dart [wsBase]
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
  final events = <MapEntry<String, Object?>>[];
  client.onEvent = (event, payload) {
    events.add(MapEntry(event, payload));
    stdout.writeln('[emit-js] event=$event payload=${jsonEncode(payload).substring(0, jsonEncode(payload).length.clamp(0, 200))}');
  };
  await client.connect();
  await client.invoke('plugin:app|version', null); // sanity

  // 1. Point model2 at the local echo SSE server.
  final cfg = {
    'id': 'a3-echo-config',
    'name': 'A3 echo',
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
  final saved = await client.invoke('save_api_configurations', {'configs': [cfg]});
  stdout.writeln('save_api_configurations: ok=${saved.ok} err=${saved.error}');
  final assigned = await client.invoke('save_model_assignments', {
    'assignments': {'model2_config_id': 'a3-echo-config'},
  });
  stdout.writeln('save_model_assignments: ok=${assigned.ok} err=${assigned.error}');

  // 2. Session + listeners.
  final session = await client.invoke('chat_v2_create_session', {'mode': 'chat', 'title': 'A3-e2e'});
  final sessionJson = session.decoded as Map;
  final sessionId = sessionJson['id'] as String;
  stdout.writeln('session id: $sessionId');
  final l1 = await client.listen('chat_v2_event_$sessionId', {'kind': 'Any'}, (p) {
    stdout.writeln('[stream event] ${jsonEncode(p).substring(0, jsonEncode(p).length.clamp(0, 240))}');
  });
  final l2 = await client.listen('chat_v2_session_$sessionId', {'kind': 'Any'}, (p) {
    stdout.writeln('[session event] ${jsonEncode(p).substring(0, jsonEncode(p).length.clamp(0, 240))}');
  });

  stdout.writeln('listen results: event=${l1.ok}/${l1.error} session=${l2.ok}/${l2.error}');

  // 3. Send a message; deltas stream via chat_v2_event_* events.
  final res = await client.invoke('chat_v2_send_message', {
    'request': {
      'sessionId': sessionId,
      'content': '你好',
      'userMessageId': 'a3e2e-user-1',
      'assistantMessageId': 'a3e2e-asst-1',
    },
  });
  stdout.writeln('chat_v2_send_message: ok=${res.ok} json=${res.json?.substring(0, (res.json ?? '').length.clamp(0, 200))} err=${res.error}');

  // 4. Wait for stream to finish, then dump collected event names.
  await Future.delayed(const Duration(seconds: 12));
  final names = events.map((e) => e.key).toSet().toList();
  stdout.writeln('collected event channels: $names');
  final streamEvents = events.where((e) => e.key.startsWith('chat_v2_event_')).length;
  stdout.writeln(streamEvents > 0
      ? 'A3 E2E: received $streamEvents streaming frames — PASS'
      : 'A3 E2E: no stream frames received — check echo server/LLM config');
  await client.close();
  exit(streamEvents > 0 ? 0 : 1);
}
