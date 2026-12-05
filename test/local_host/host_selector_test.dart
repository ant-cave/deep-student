// B9：HostSelector 模式决策单测。
import 'package:flutter_test/flutter_test.dart';
import 'package:ds_flutter_client/local_host/host_selector.dart';

void main() {
  group('HostSelector.decide', () {
    test('强制本地', () {
      final d = HostSelector.decide(HostMode.local, localStartOk: false);
      expect(d.useLocal, isTrue);
      expect(d.reason, contains('强制本地'));
    });
    test('强制远程', () {
      final d = HostSelector.decide(HostMode.remote, localStartOk: true);
      expect(d.useLocal, isFalse);
    });
    test('自动：本地就绪 → 本地', () {
      final d = HostSelector.decide(HostMode.auto, localStartOk: true);
      expect(d.useLocal, isTrue);
      expect(d.reason, contains('自动'));
    });
    test('自动：本地未就绪 → 远程', () {
      final d = HostSelector.decide(HostMode.auto, localStartOk: false);
      expect(d.useLocal, isFalse);
      expect(d.reason, contains('切换远程'));
    });
  });

  group('模式字符串往返', () {
    test('local/remote/auto', () {
      for (final m in HostMode.values) {
        expect(hostModeFromString(hostModeToString(m)), m);
      }
    });
    test('未知字符串/空 → auto', () {
      expect(hostModeFromString(null), HostMode.auto);
      expect(hostModeFromString('bogus'), HostMode.auto);
    });
    test('切换警示文案包含数据不互通说明', () {
      expect(kModeSwitchWarning, contains('不互通'));
    });
    test('pref key 稳定', () {
      expect(kHostModePrefKey, 'ds_host_mode');
    });
  });
}
