// 探测 qbank_create_question 参数变体
import 'dart:async';
import 'dart:convert';
import 'package:ds_flutter_client/client.dart';

Future<void> tryCmd(DsProtocolClient c, String cmd, Object? args) async {
  try {
    final r = await c.invoke(cmd, args).timeout(const Duration(seconds: 15));
    final enc = r.ok ? jsonEncode(r.decoded) : 'ERR: ${r.error}';
    print('OK  $cmd → ${enc.substring(0, enc.length.clamp(0, 200))}');
  } catch (e) {
    print('FAIL $cmd → $e');
  }
}

Future<void> main(List<String> args) async {
  final client = DsProtocolClient(args[0], token: args[1]);
  await client.connect();
  // 变体1: source_type=manual
  await tryCmd(client, 'qbank_create_question', {
    'params': {
      'exam_id': 'flutter-b6-e2e',
      'content': 'probe1 单选 1+1=?',
      'question_type': 'single_choice',
      'options': [
        {'key': 'A', 'content': '2'},
        {'key': 'B', 'content': '3'},
      ],
      'answer': 'A',
      'source_type': 'manual',
    }
  });
  await client.close();
}
