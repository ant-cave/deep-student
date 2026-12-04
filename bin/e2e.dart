/// End-to-end smoke against the real DeepStudent WebUI Host.
/// Usage: dart run bin/e2e.dart <wsBase> [token]
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:ds_flutter_client/client.dart';

Future<void> main(List<String> args) async {
  final base = args.isNotEmpty ? args[0] : 'ws://127.0.0.1:1428/api/ws';
  final token = args.length > 1 ? args[1] : null;

  // --- A1: token auth against real host ---
  final client = DsProtocolClient(
    base,
    token: token,
    baseBackoff: const Duration(milliseconds: 300),
    inFlightResendAfter: const Duration(seconds: 3),
    maxInFlightResends: 10,
  );
  final states = <DsConnectionState>[];
  client.stateStream.listen(states.add);
  await client.connect();

  var version = await client.invoke('plugin:app|version', null);
  stdout.writeln('[A1] invoke plugin:app|version -> ok=${version.ok} decoded=${version.decoded}');
  var name = await client.invoke('plugin:app|name', null);
  stdout.writeln('[A1] invoke plugin:app|name -> ok=${name.ok} decoded=${name.decoded}');

  // --- A2: kill & auto-recover test is driven externally; here we verify
  // state transitions happened (connecting -> connected).
  stdout.writeln('[A2] state transitions observed: $states');

  // --- A3: streaming via chat_v2 if available. Try a channel-streamed
  // command and log any incremental frames; also just log result.
  final (:result, :stream) =
      client.streamInvoke('chat_v2_send', {'message': '你好，请用一句话介绍你自己。'});
  final sub = stream.listen(
    (chunk) => stdout.writeln('[A3] stream chunk: $chunk'),
    onError: (e) => stdout.writeln('[A3] stream error: $e'),
    onDone: () => stdout.writeln('[A3] stream done'),
  );
  final res = await result.timeout(const Duration(seconds: 60), onTimeout: () {
    stdout.writeln('[A3] chat_v2_send timed out (may not exist in this Host build)');
    return InvokeResult.failure('timeout');
  });
  stdout.writeln('[A3] chat_v2_send result: ok=${res.ok} json=${res.json?.substring(0, res.json!.length.clamp(0, 300))}');
  await sub.cancel();

  await client.close();
  stdout.writeln('E2E DONE');
  exit(0);
}
