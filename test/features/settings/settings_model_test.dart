import 'package:flutter_test/flutter_test.dart';

import 'package:ds_flutter_client/features/settings/settings_model.dart';

void main() {
  group('解析（L02 契约）', () {
    test('ApiConfig 全字段', () {
      final a = ApiConfig.fromJson({
        'id': 'cfg1', 'name': 'DeepSeek 主力', 'vendorId': 'v1', 'vendorName': 'DeepSeek',
        'providerType': 'openai', 'apiProtocol': 'chat', 'model': 'deepseek-chat', 'enabled': false,
      });
      expect(a.name, 'DeepSeek 主力');
      expect(a.enabled, false);
      expect(a.model, 'deepseek-chat');
    });

    test('parseApiConfigs 列表/包装/空', () {
      expect(parseApiConfigs([
        {'id': 'a', 'name': 'x'},
      ]).length, 1);
      expect(parseApiConfigs({'configs': [
        {'id': 'b', 'name': 'y'},
      ]}).length, 1);
      expect(parseApiConfigs(null).isEmpty, true);
    });

    test('VendorConfig 内置/只读/排序', () {
      final v = VendorConfig.fromJson({
        'id': 'v1', 'name': 'SiliconFlow', 'providerType': 'openai',
        'baseUrl': 'https://api.siliconflow.cn', 'isBuiltin': true, 'isReadOnly': true, 'sortOrder': 3,
      });
      expect(v.isBuiltin, true);
      expect(v.isReadOnly, true);
      expect(v.sortOrder, 3);
    });

    test('parseVendorConfigs 包装', () {
      expect(parseVendorConfigs({'vendors': [
        {'id': 'v', 'name': 'n'},
      ]}).length, 1);
    });

    test('ModelAssignments snake_case 槽位', () {
      final m = ModelAssignments.fromJson({
        'model2_config_id': 'cfg1',
        'embedding_model_config_id': null,
        'unknown_slot': 42,
      });
      expect(m.slot('model2_config_id'), 'cfg1');
      expect(m.slot('embedding_model_config_id'), null);
      expect(m.slot('unknown_slot'), null); // 非字符串槽位忽略
    });

    test('槽位标签覆盖上游主要槽位', () {
      expect(kModelSlotLabels.containsKey('model2_config_id'), true);
      expect(kModelSlotLabels.containsKey('embedding_model_config_id'), true);
      expect(kModelSlotLabels.containsKey('qbank_ai_grading_model_config_id'), true);
    });
  });

  group('同步/治理（L20/L21/L23）', () {
    test('SyncStatus camelCase', () {
      final s = SyncStatus.fromJson(
          {'state': 'running', 'pendingCount': 5, 'lastSyncAt': '2026-12-05', 'quarantinedCount': 1});
      expect(s.state, 'running');
      expect(s.pendingCount, 5);
    });

    test('SyncStatus snake_case 兼容', () {
      final s = SyncStatus.fromJson(
          {'status': 'idle', 'pending_count': 2, 'quarantined_count': 0});
      expect(s.state, 'idle');
      expect(s.pendingCount, 2);
    });

    test('DatabaseStatus 多命名兼容', () {
      final d = DatabaseStatus.fromJson({'tableCount': 30, 'row_count': 1200, 'pageSize': 4096});
      expect(d.tableCount, 30);
      expect(d.rowCount, 1200);
      expect(d.sizeBytes, 4096);
    });
  });

  test('fmtBytes 分级', () {
    expect(fmtBytes(null), '—');
    expect(fmtBytes(512), '512 B');
    expect(fmtBytes(2048), '2.0 KB');
    expect(fmtBytes(5 << 20), '5.0 MB');
    expect(fmtBytes(3 << 30), '3.0 GB');
  });
}
