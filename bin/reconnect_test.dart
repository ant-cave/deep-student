/// A2 live evidence: invoke, kill Host mid-flight, restart it, verify the
/// client auto-reconnects and the unanswered command completes (re-sent).
/// Usage: dart run bin/reconnect_test.dart
import 'dart:async';
import 'dart:io';

import 'package:ds_flutter_client/client.dart';

Future<void> main(List<String> args) async {
  final base = 'ws://127.0.0.1:1428/api/ws';
  final client = DsProtocolClient(
    base,
    baseBackoff: const Duration(milliseconds: 400),
    inFlightResendAfter: const Duration(seconds: 3),
    maxInFlightResends: 20,
  );
  final transitions = <String>[];
  client.stateStream.listen((s) => transitions.add(s.name));

  await client.connect();
  final ok = await client.invoke('plugin:app|version', null);
  stdout.writeln('pre-kill invoke: ok=${ok.ok} decoded=${ok.decoded}');

  // Fire an invoke and kill the Host immediately, before it can answer.
  final fut = client.invoke('plugin:app|version', null);
  await Process.run('pkill', ['-f', 'web/server/main.ts']);
  stdout.writeln('Host killed at ${DateTime.now()}');

  // Wait, then restart the Host exactly as PROTOCOL_NOTES documents.
  await Future.delayed(const Duration(seconds: 2));
  final up = await Process.start('/opt/node24/bin/node',
      ['--experimental-strip-types', 'web/server/main.ts', '--no-auth', '--host', '127.0.0.1', '--port', '1428'],
      workingDirectory: '/root/deep-student',
      mode: ProcessStartMode.detached);
  stdout.writeln('Host restarted (pid ${up.pid})');

  // The client should reconnect and re-send the in-flight invoke.
  final res = await fut.timeout(const Duration(seconds: 30), onTimeout: () => InvokeResult.failure('timeout'));

  stdout.writeln('post-restart in-flight invoke: ok=${res.ok} decoded=${res.decoded}');
  stdout.writeln('state transitions: $transitions');

  // Sanity: a fresh invoke after recovery, retried while backoff settles.
  InvokeResult again = InvokeResult.failure('not-tried');
  for (var i = 0; i < 15; i++) {
    again = await client.invoke('plugin:app|version', null);
    if (again.ok) break;
    await Future.delayed(const Duration(seconds: 2));
  }
  stdout.writeln('fresh invoke after recovery: ok=${again.ok} decoded=${again.decoded}');

  await client.close();
  final pass = ok.ok && res.ok && again.ok;
  stdout.writeln(pass ? 'A2 LIVE EVIDENCE: PASS' : 'A2 LIVE EVIDENCE: FAIL');
  exit(pass ? 0 : 1);
}
