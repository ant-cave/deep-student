// probe3: qbank_batch_create_questions 变体
import 'dart:async';
import 'dart:convert';
import 'package:ds_flutter_client/client.dart';

Future<void> tryCmd(DsProtocolClient c, String cmd, Object? args) async {
  try {
    final r = await c.invoke(cmd, args).timeout(const Duration(seconds: 15));
    final enc = r.ok ? jsonEncode(r.decoded) : 'ERR: ${r.error}';
    print('OK  $cmd → ${enc.substring(0, enc.length.clamp(0, 250))}');
  } catch (e) {
    print('FAIL $cmd → $e');
  }
}

Future<void> main(List<String> args) async {
  final client = DsProtocolClient(args[0], token: args[1]);
  await client.connect();
  await tryCmd(client, 'qbank_batch_create_questions', {
    'paramsList': [
      {
        'exam_id': 'flutter-b6-e2e',
        'content': 'probe-batch 单选 1+1=?',
        'question_type': 'single_choice',
        'options': [
          {'key': 'A', 'content': '2'},
          {'key': 'B', 'content': '3'},
        ],
        'answer': 'A',
        'source_type': 'manual',
      }
    ]
  });
  await client.close();
}
