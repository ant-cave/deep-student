import 'dart:convert';
import 'package:web_socket_channel/io.dart';

Future<void> main() async {
  final channel = IOWebSocketChannel.connect(Uri.parse('ws://127.0.0.1:1428/api/ws'));
  await channel.ready;
  channel.stream.listen((m) {
    final s = m.toString();
    print('RAW: ${s.substring(0, s.length.clamp(0, 300))}');
  });
  channel.sink.add(jsonEncode({'type':'invoke','cmd':'plugin:event|listen','callback':111,'error':112,
    'payload':{'contentType':'application/json','data':jsonEncode({'event':'probe2','target':{'kind':'Any'},'handler':111})},'headers':{}}));
  await Future.delayed(const Duration(milliseconds: 500));
  channel.sink.add(jsonEncode({'type':'invoke','cmd':'plugin:event|emit','callback':211,'error':212,
    'payload':{'contentType':'application/json','data':jsonEncode({'event':'probe2','payload':'{"x":1}'})},'headers':{}}));
  await Future.delayed(const Duration(seconds: 2));
  await channel.sink.close();
}
