// probe4: create with minimal required fields + long timeout
import 'dart:async';
import 'dart:convert';
import 'package:ds_flutter_client/client.dart';

Future<void> main(List<String> args) async {
  final client = DsProtocolClient(args[0], token: args[1]);
  await client.connect();
  final sw = Stopwatch()..start();
  try {
    final r = await client.invoke('qbank_create_question', {
      'params': {
        'exam_id': 'flutter-b6-e2e',
        'content': 'probe-min 单选 2+2=?',
      }
    }).timeout(const Duration(seconds: 90));
    final enc = r.ok ? jsonEncode(r.decoded) : 'ERR: ${r.error}';
    print('DONE in ${sw.elapsedMilliseconds}ms → ${enc.substring(0, enc.length.clamp(0, 300))}');
  } catch (e) {
    print('FAIL after ${sw.elapsedMilliseconds}ms → $e');
  }
  await client.close();
}
