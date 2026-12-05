// plugin_model_test.dart — 插件工坊模型单测
import 'package:flutter_test/flutter_test.dart';
import 'package:ds_flutter_client/features/plugin_workshop/plugin_model.dart';

PluginInfo p({
  String id = 'a',
  bool enabled = false,
  String state = 'stopped',
}) =>
    PluginInfo(
      id: id,
      label: '插件$id',
      blurb: '描述$id',
      kind: 'channel',
      state: state,
      enabled: enabled,
      configured: true,
      bound: false,
    );

void main() {
  group('PluginInfo 解析（F1 defs）', () {
    test('全字段', () {
      final x = PluginInfo.fromJson({
        'id': 'ilinkbot', 'label': '微信 iLink Bot', 'blurb': '收发微信消息',
        'kind': 'channel', 'state': 'stopped', 'enabled': false,
        'configured': false, 'bound': false, 'error': null,
      });
      expect(x.id, 'ilinkbot');
      expect(x.kind, 'channel');
      expect(x.enabled, false);
      expect(x.toJson()['label'], '微信 iLink Bot');
    });
    test('缺省容错', () {
      final x = PluginInfo.fromJson({'id': 'x'});
      expect(x.state, 'stopped');
      expect(x.enabled, false);
    });
    test('parsePluginList null/空容错', () {
      expect(parsePluginList(null), isEmpty);
      expect(parsePluginList([p().toJson()]).single.id, 'a');
      expect(parsePluginStatus(null), isNull);
    });
  });

  group('PluginStatusSnapshot 解析', () {
    test('含 loginStatus/lastError', () {
      final s = PluginStatusSnapshot.fromJson({
        'state': 'running', 'enabled': true, 'configured': true, 'bound': true,
        'loginStatus': 'online', 'accountId': 'acc1', 'lastError': null,
      });
      expect(s.state, 'running');
      expect(s.loginStatus, 'online');
      expect(s.accountId, 'acc1');
    });
  });

  group('展示辅助', () {
    test('stateColorOf 颜色映射', () {
      expect(stateColorOf('running'), 0xFF4CAF50);
      expect(stateColorOf('error'), 0xFFF44336);
      expect(stateColorOf('stopped'), 0xFF757575);
      expect(stateColorOf('disabled'), 0xFF9E9E9E);
    });
    test('sortPlugins enabled 优先 + id 稳定', () {
      final sorted = sortPlugins([
        p(id: 'c', enabled: false),
        p(id: 'b', enabled: true),
        p(id: 'a', enabled: true),
      ]);
      expect(sorted.map((e) => e.id).toList(), ['a', 'b', 'c']);
    });
    test('summarizeConfig 脱敏截断', () {
      expect(summarizeConfig(null), '（无配置）');
      final long = summarizeConfig({'k': 'x' * 1000});
      expect(long.length, lessThan(502));
      expect(long.endsWith('…'), true);
    });
  });

  test('kPluginStates 白名单与 F1 defs 对齐', () {
    expect(kPluginStates.contains('running'), true);
    expect(kPluginStates.contains('stopped'), true);
  });
}
