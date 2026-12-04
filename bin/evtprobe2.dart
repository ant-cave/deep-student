import 'dart:convert';
import 'package:ds_flutter_client/client.dart';
import 'package:ds_flutter_client/wire.dart';

Future<void> main() async {
  final client = DsProtocolClient('ws://127.0.0.1:1428/api/ws');
  client.onEvent = (e, p) => print('[recv] event=$e payload=$p');
  await client.connect();
  await client.listen('probe_event', {'kind': 'Any'}, (p) => print('[handler] $p'));
  // listen-js ack frame carries handlerId; log raw everything by wrapping decode:
  final r = await client.invoke('plugin:event|emit', {'event': 'probe_event', 'payload': jsonEncode({'hello': 1})});
  print('emit ok=${r.ok}');
  await Future.delayed(const Duration(seconds: 2));
  await client.close();
}
