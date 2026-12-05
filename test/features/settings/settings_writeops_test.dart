// settings_writeops_test.dart — 设置页写操作模型单测
import 'package:flutter_test/flutter_test.dart';
import 'package:ds_flutter_client/features/settings/settings_writeops.dart';

void main() {
  group('BackupInfo（L21 BackupInfoResponse）', () {
    test('全字段解析', () {
      final b = BackupInfo.fromJson({
        'path': '/data/backups/backup-20261205.tar.gz',
        'created_at': '2026-12-05T00:30:50Z',
        'size': 1048576,
        'backup_type': 'full',
        'recovery_kind': 'standard',
        'restorable': true,
        'databases': ['chat_v2', 'mistakes'],
      });
      expect(b.fileName, 'backup-20261205.tar.gz');
      expect(b.sizeLabel, '1.0 MB');
      expect(b.restorable, true);
      expect(b.databases.length, 2);
    });
    test('Windows 路径 fileName + 小尺寸', () {
      final b = BackupInfo.fromJson({
        'path': 'C:\\backups\\x.tar.gz', 'created_at': '', 'size': 512,
        'backup_type': '', 'recovery_kind': '', 'restorable': false,
        'databases': [],
      });
      expect(b.fileName, 'x.tar.gz');
      expect(b.sizeLabel, '0.5 KB');
    });
    test('parseBackupList 容错', () {
      expect(parseBackupList(null), isEmpty);
      // 非 Map 元素跳过（不抛异常、不产出坏条目）
      expect(parseBackupList([1, 'x']), isEmpty);
      expect(parseBackupList([{'path': 'p', 'size': 1}]), hasLength(1));
    });
  });

  group('AuditLog（L21 实测 {logs:[...]} 包装）', () {
    test('包装对象解析（真机实测结构）', () {
      final logs = parseAuditLogs({
        'logs': [
          {
            'id': 'e8437cdf', 'timestamp': '2026-12-05T00:30:50.739+00:00',
            'operation_type': 'Migration', 'target': 'mistakes',
            'status': 'Completed', 'duration_ms': 67, 'error_message': null,
          }
        ]
      });
      expect(logs, hasLength(1));
      expect(logs.single.operationType, 'Migration');
      expect(logs.single.durationMs, 67);
    });
    test('裸数组兼容', () {
      expect(parseAuditLogs([
        {'id': 'x', 'operation_type': 'Backup', 'target': 'db', 'status': 'Completed'}
      ]).single.operationType, 'Backup');
    });
    test('非法类型容错', () {
      expect(parseAuditLogs(null), isEmpty);
      expect(parseAuditLogs(42), isEmpty);
    });
  });

  group('BackupJobStart（BackupJobStartResponse）', () {
    test('解析', () {
      final j = parseBackupJobStart({
        'job_id': 'job1', 'kind': 'backup', 'status': 'started', 'message': 'ok'
      });
      expect(j?.jobId, 'job1');
      expect(j?.status, 'started');
      expect(parseBackupJobStart(null), isNull);
    });
  });

  group('run_backup 请求构造', () {
    test('optional 省略', () {
      expect(buildRunBackupRequest(), isEmpty);
    });
    test('带类型', () {
      final m = buildRunBackupRequest(backupType: 'full', includeAssets: false);
      expect(m, {'backupType': 'full', 'includeAssets': false});
    });
  });

  group('API 配置写链路（L02 get→patch→save 全量回传）', () {
    final sample = [
      {
        'id': 'b3-echo-config', 'name': 'B3 echo', 'apiKey': 'old-key',
        'baseUrl': 'http://127.0.0.1:18901/v1', 'enabled': true,
      },
      {
        'id': 'other', 'name': 'Other', 'apiKey': 'k2', 'baseUrl': 'u', 'enabled': false,
      },
    ];
    test('patchApiConfigs 只改目标项', () {
      final patched = patchApiConfigs(sample, 'b3-echo-config', {'apiKey': 'new-key'});
      expect(patched[0]['apiKey'], 'new-key');
      expect(patched[0]['name'], 'B3 echo'); // 其余字段保留
      expect(patched[1]['apiKey'], 'k2'); // 其他项不动
      expect(patched[0]['baseUrl'], 'http://127.0.0.1:18901/v1');
    });
    test('patch 不存在的 id → 原样返回', () {
      final patched = patchApiConfigs(sample, 'nope', {'apiKey': 'x'});
      expect(patched[0]['apiKey'], 'old-key');
    });
    test('patch null 容错', () {
      expect(patchApiConfigs(null, 'x', {'apiKey': 'y'}), isEmpty);
    });
    test('buildNewVendorConfig 18 required 全量', () {
      final v = buildNewVendorConfig(
          id: 'v1', name: '厂商', baseUrl: 'https://api.x.com', apiKey: 'k');
      const required = [
        'id', 'name', 'providerType', 'authMode', 'apiProtocol',
        'supportsOpenaiResponses', 'baseUrl', 'apiKey', 'apiKeys', 'headers',
        'rateLimitPerMinute', 'defaultTimeoutMs', 'notes', 'isBuiltin',
        'isReadOnly', 'sortOrder', 'maxTokensLimit', 'websiteUrl',
      ];
      for (final k in required) {
        expect(v.containsKey(k), true, reason: '缺字段 $k');
      }
      expect(v['apiKeys'], ['k']);
    });
    test('buildNewApiConfig 47 required 全量（L02 ApiConfig）', () {
      final c = buildNewApiConfig(
          id: 'c1', name: '配置', vendorId: 'v', vendorName: '厂商',
          baseUrl: 'https://api.x.com', apiKey: 'k', model: 'm');
      const required = [
        'id', 'name', 'vendorId', 'vendorName', 'providerType', 'providerScope',
        'authMode', 'apiProtocol', 'supportsOpenaiResponses', 'apiKey',
        'baseUrl', 'model', 'isMultimodal', 'isReasoning', 'isEmbedding',
        'isReranker', 'isImageGeneration', 'enabled', 'modelAdapter',
        'maxOutputTokens', 'temperature', 'supportsTools', 'geminiApiVersion',
        'isBuiltin', 'isReadOnly', 'reasoningEffort', 'reasoningMode',
        'thinkingEnabled', 'thinkingBudget', 'includeThoughts', 'minP', 'topK',
        'enableThinking', 'supportsReasoning', 'headers', 'topPOverride',
        'frequencyPenaltyOverride', 'presencePenaltyOverride',
        'repetitionPenalty', 'reasoningSplit', 'effort', 'verbosity',
        'isFavorite', 'maxTokensLimit', 'contextWindow', 'extraBody',
        'resolvedAdapterId',
      ];
      for (final k in required) {
        expect(c.containsKey(k), true, reason: '缺字段 $k');
      }
      expect(c.length, 47);
    });
    test('buildTestConnectionRequest', () {
      final m = buildTestConnectionRequest(apiKey: 'k', apiBase: 'u', apiProtocol: 'openai_chat_completions');
      expect(m, {'apiKey': 'k', 'apiBase': 'u', 'apiProtocol': 'openai_chat_completions'});
      expect(buildTestConnectionRequest(apiKey: 'k', apiBase: 'u'), {'apiKey': 'k', 'apiBase': 'u'});
    });
  });

  group('危险操作白名单', () {
    test('恢复/覆盖类均有确认文案', () {
      for (final op in [
        'data_governance_restore_backup',
        'data_governance_import_zip',
        'data_governance_delete_backup',
        'data_governance_purge_all_data',
        'data_governance_cleanup_audit_logs',
        'restore_default_api_configs',
      ]) {
        expect(kDangerousWriteOps.containsKey(op), true, reason: '缺 $op');
        expect(kDangerousWriteOps[op]!.isNotEmpty, true);
      }
    });
  });
}
