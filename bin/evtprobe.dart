import 'dart:convert';
import 'dart:io';
import 'package:ds_flutter_client/client.dart';

Future<void> main(List<String> args) async {
  final client = DsProtocolClient('ws://127.0.0.1:1428/api/ws');
  client.onEvent = (e, p) => stdout.writeln('[recv] event=$e payload=$p');
  await client.connect();
  var got = 0;
  await client.listen('probe_event', {'kind': 'Any'}, (p) => got++);
  // Emit through the same event plugin (fan-out to all JS listeners).
  final r = await client.invoke('plugin:event|emit', {'event': 'probe_event', 'payload': jsonEncode({'hello': 1})});
  stdout.writeln('emit result ok=${r.ok} err=${r.error}');
  await Future.delayed(const Duration(seconds: 2));
  stdout.writeln('got=$got');
  await client.close();
  exit(got > 0 ? 0 : 1);
}
