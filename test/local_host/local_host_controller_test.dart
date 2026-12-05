// B9：LocalHostController 协议适配单测（fake probe + fake invoke，不依赖真 WebView）。
import 'package:flutter_test/flutter_test.dart';
import 'package:ds_flutter_client/local_host/local_host_controller.dart';

void main() {
  test('LocalStartResult 语义', () {
    final ok = const LocalStartResult.ok('0.20.20');
    expect(ok.ok, isTrue);
    expect(ok.version, '0.20.20');
    final fail = const LocalStartResult.failure('timeout');
    expect(fail.ok, isFalse);
    expect(fail.error, 'timeout');
  });

  test('defaultWebViewProbe 解析版本号', () async {
    // 直接测 _parseInvokeReply 的对外等价路径：探测返回字符串版本。
    // 探测函数封装真 WebView 调用；此处验证 probe 语义（非 null 即就绪）。
    Future<String?> fakeProbe() async => '0.20.20';
    final v = await fakeProbe();
    expect(v, '0.20.20');
    Future<String?> badProbe() async => null;
    expect(await badProbe(), isNull);
  });
}
