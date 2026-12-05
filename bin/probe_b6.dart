// 探测各 qbank/insights 命令响应情况
import 'dart:async';
import 'dart:convert';

import 'package:ds_flutter_client/client.dart';

Future<void> tryCmd(DsProtocolClient c, String cmd, Object? args) async {
  try {
    final r = await c.invoke(cmd, args).timeout(const Duration(seconds: 12));
    final out = r.ok
        ? (r.decoded is String
            ? (r.decoded as String).substring(0, (r.decoded as String).length.clamp(0, 120))
            : jsonEncode(r.decoded).substring(0, jsonEncode(r.decoded).length.clamp(0, 120)))
        : 'ERR: ${r.error}';
    print('OK  $cmd → $out');
  } catch (e) {
    print('FAIL $cmd → $e');
  }
}

Future<void> main(List<String> args) async {
  final client = DsProtocolClient(args[0], token: args[1]);
  await client.connect();
  await tryCmd(client, 'plugin:app|version', {});
  await tryCmd(client, 'qbank_get_stats', {'examId': 'flutter-b6-e2e'});
  await tryCmd(client, 'qbank_list_questions', {
    'request': {'exam_id': '', 'page': 1, 'page_size': 10}
  });
  await tryCmd(client, 'qbank_list_mistakes', {
    'request': {'page': 1, 'page_size': 10}
  });
  await tryCmd(client, 'study_time_range', {'from': '2026-01-01', 'to': '2026-12-05'});
  await tryCmd(client, 'mastery_get_overview', {'limit': 5});
  await tryCmd(client, 'qbank_get_learning_trend', {
    'request': {'start_date': '2026-01-01', 'end_date': '2026-12-05', 'exam_id': null}
  });
  await tryCmd(client, 'qbank_get_activity_heatmap',
      {'request': {'year': 2026, 'exam_id': null}});
  await tryCmd(client, 'qbank_get_check_in_calendar',
      {'request': {'year': 2026, 'month': 12, 'exam_id': null}});
  await tryCmd(client, 'qbank_create_question', {
    'params': {
      'exam_id': 'flutter-b6-e2e',
      'content': 'probe 单选 1+1=?',
      'question_type': 'single_choice',
      'options': [
        {'key': 'A', 'content': '2'},
        {'key': 'B', 'content': '3'},
      ],
      'answer': 'A',
      'source_type': 'manual_create',
    }
  });
  await client.close();
}
