/// B9：本地/远程 Host 统一接口。远程实现包 [DsProtocolClient]，本地实现包
/// [LocalHostController]；HostSelector 按模式二选一（MVP 不双活）。
library;

import '../client.dart' show DsConnectionState, DsProtocolClient, InvokeResult;

abstract class DsHostHandle {
  DsConnectionState get state;
  Stream<DsConnectionState> get stateStream;

  Future<InvokeResult> invoke(String cmd, Object? args,
      {Map<String, String>? headers});

  ({Future<InvokeResult> result, Stream<Object?> stream}) streamInvoke(
      String cmd, Object? args,
      {Map<String, String>? headers});

  Future<InvokeResult> listen(
      String event, Object? target, void Function(Object? payload) handler);

  Future<void> close();
}

/// 远程 Host：薄包装现有 WebSocket 协议客户端。
class RemoteHostHandle implements DsHostHandle {
  final DsProtocolClient client;
  RemoteHostHandle(this.client);

  @override
  DsConnectionState get state => client.state;

  @override
  Stream<DsConnectionState> get stateStream => client.stateStream;

  @override
  Future<InvokeResult> invoke(String cmd, Object? args,
          {Map<String, String>? headers}) =>
      client.invoke(cmd, args, headers: headers);

  @override
  ({Future<InvokeResult> result, Stream<Object?> stream}) streamInvoke(
          String cmd, Object? args,
          {Map<String, String>? headers}) =>
      client.streamInvoke(cmd, args, headers: headers);

  @override
  Future<InvokeResult> listen(
          String event, Object? target, void Function(Object? payload) handler) =>
      client.listen(event, target, handler);

  @override
  Future<void> close() async {
    await client.close();
  }
}
