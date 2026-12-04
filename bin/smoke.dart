// CLI smoke: dart run bin/smoke.dart [wsUrl] [cmd] [argsJson]
// Exercises connect -> queued invoke -> response, printing the result.
import 'dart:convert';

import 'package:ds_flutter_client/client.dart';

Future<void> main(List<String> args) async {
  final wsUrl = args.isNotEmpty ? args[0] : 'ws://127.0.0.1:1428/api/ws';
  final cmd = args.length > 1 ? args[1] : 'plugin:app|version';
  final argsJson = args.length > 2 ? args[2] : '{}';

  final client = DsProtocolClient(wsUrl);
  // Issue the invoke BEFORE connect to prove outbound-queue flush works.
  final future = client.invoke(cmd, jsonDecode(argsJson));
  await client.connect();
  final result = await future;
  print('invoke $cmd -> ${result.ok ? "OK" : "ERROR"}');
  if (result.ok) {
    print('json: ${result.json}');
  } else {
    print('error: ${result.error}');
  }
  await client.close();
}
