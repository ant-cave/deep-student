// settings_model.dart — 设置页数据模型（只读为主，写操作显式标注）
// 协议出处（上游只读精读 contracts/ipc/）：
// - L02-llm-manager.json：get_api_configurations / get_vendor_configs / get_model_assignments /
//   get_model_profiles / check_api_config_status / test_api_connection / save_vendor_configs(写)
//   + $defs: ApiConfig / VendorConfig / ModelAssignments / ModelProfile
// - L20-sync.json：data_governance_get_sync_status / data_governance_list_unsynced_items /
//   data_governance_run_sync(写)
// - L21-backup-governance.json：data_governance_get_backup_list / data_governance_get_database_status
// - L23-sync-providers.json：cloud_sync_get_status / cloud_sync_get_device_id
// - src/features/settings/components/useSettingsNavigation.tsx：tab 分组（本页按上游移动形态收敛）
import 'dart:convert';

/// ApiConfig（L02 $defs/ApiConfig，camelCase）
class ApiConfig {
  final String id;
  final String name;
  final String? vendorId;
  final String? vendorName;
  final String? providerType;
  final String? apiProtocol;
  final String? model;
  final bool enabled;
  ApiConfig({
    required this.id,
    required this.name,
    this.vendorId,
    this.vendorName,
    this.providerType,
    this.apiProtocol,
    this.model,
    this.enabled = true,
  });

  factory ApiConfig.fromJson(Object? j) {
    final m = (j as Map?)?.cast<String, Object?>() ?? const {};
    return ApiConfig(
      id: (m['id'] ?? '') as String,
      name: (m['name'] ?? '') as String,
      vendorId: m['vendorId'] as String?,
      vendorName: m['vendorName'] as String?,
      providerType: m['providerType'] as String?,
      apiProtocol: m['apiProtocol'] as String?,
      model: (m['model'] ?? m['defaultModel']) as String?,
      enabled: m['enabled'] is bool ? m['enabled'] as bool : true,
    );
  }
}

/// VendorConfig（L02 $defs/VendorConfig）
class VendorConfig {
  final String id;
  final String name;
  final String? providerType;
  final String? baseUrl;
  final bool isBuiltin;
  final bool isReadOnly;
  final int sortOrder;
  VendorConfig({
    required this.id,
    required this.name,
    this.providerType,
    this.baseUrl,
    this.isBuiltin = false,
    this.isReadOnly = false,
    this.sortOrder = 0,
  });

  factory VendorConfig.fromJson(Object? j) {
    final m = (j as Map?)?.cast<String, Object?>() ?? const {};
    return VendorConfig(
      id: (m['id'] ?? '') as String,
      name: (m['name'] ?? '') as String,
      providerType: m['providerType'] as String?,
      baseUrl: m['baseUrl'] as String?,
      isBuiltin: m['isBuiltin'] is bool ? m['isBuiltin'] as bool : false,
      isReadOnly: m['isReadOnly'] is bool ? m['isReadOnly'] as bool : false,
      sortOrder: (m['sortOrder'] ?? 0) as int,
    );
  }
}

/// ModelAssignments（L02 $defs/ModelAssignments，snake_case 槽位）
class ModelAssignments {
  final Map<String, String?> slots;
  ModelAssignments(this.slots);
  String? slot(String k) => slots[k];

  factory ModelAssignments.fromJson(Object? j) {
    final m = (j as Map?)?.cast<String, Object?>() ?? const {};
    return ModelAssignments(m.map((k, v) => MapEntry(k, v is String ? v : null)));
  }
}

/// 上游模型槽位中文标签（useSettingsNavigation/ModelsTab 槽位语义）
const kModelSlotLabels = <String, String>{
  'model2_config_id': '对话模型',
  'review_analysis_model_config_id': '复习分析',
  'anki_card_model_config_id': 'Anki 制卡',
  'qbank_ai_grading_model_config_id': '题库 AI 判分',
  'qbank_ai_generation_model_config_id': '题库 AI 生成',
  'embedding_model_config_id': '向量嵌入',
};

/// data_governance_get_sync_status 结果（L20；字段宽松解析）
class SyncStatus {
  final String? state; // idle|running|...
  final int? pendingCount;
  final String? lastSyncAt;
  final int? quarantinedCount;
  SyncStatus({this.state, this.pendingCount, this.lastSyncAt, this.quarantinedCount});

  factory SyncStatus.fromJson(Object? j) {
    final m = (j as Map?)?.cast<String, Object?>() ?? const {};
    int? i(String k) => m[k] is int ? m[k] as int : (m[k] is num ? (m[k] as num).toInt() : null);
    return SyncStatus(
      state: (m['state'] ?? m['status'] ?? m['phase']) as String?,
      pendingCount: i('pendingCount') ?? i('pending_count'),
      lastSyncAt: (m['lastSyncAt'] ?? m['last_sync_at']) as String?,
      quarantinedCount: i('quarantinedCount') ?? i('quarantined_count'),
    );
  }
}

/// database_status（L21 data_governance_get_database_status）
class DatabaseStatus {
  final int? tableCount;
  final int? rowCount;
  final int? sizeBytes;
  DatabaseStatus({this.tableCount, this.rowCount, this.sizeBytes});

  factory DatabaseStatus.fromJson(Object? j) {
    final m = (j as Map?)?.cast<String, Object?>() ?? const {};
    int? i(String k) => m[k] is int ? m[k] as int : (m[k] is num ? (m[k] as num).toInt() : null);
    return DatabaseStatus(
      tableCount: i('tableCount') ?? i('table_count') ?? i('tables'),
      rowCount: i('rowCount') ?? i('row_count') ?? i('rows'),
      sizeBytes: i('sizeBytes') ?? i('size_bytes') ?? i('pageSize') ?? i('page_size'),
    );
  }
}

List<ApiConfig> parseApiConfigs(Object? j) {
  final list = j is List
      ? j
      : j is Map
          ? (j['configs'] ?? j['items'] ?? j['value'] ?? const [])
          : const [];
  return list is List ? list.map((e) => ApiConfig.fromJson(e)).toList() : <ApiConfig>[];
}

List<VendorConfig> parseVendorConfigs(Object? j) {
  final list = j is List
      ? j
      : j is Map
          ? (j['vendors'] ?? j['configs'] ?? j['items'] ?? const [])
          : const [];
  return list is List ? list.map((e) => VendorConfig.fromJson(e)).toList() : <VendorConfig>[];
}

String fmtBytes(int? b) {
  if (b == null || b <= 0) return '—';
  if (b >= 1 << 30) return '${(b / (1 << 30)).toStringAsFixed(1)} GB';
  if (b >= 1 << 20) return '${(b / (1 << 20)).toStringAsFixed(1)} MB';
  if (b >= 1 << 10) return '${(b / (1 << 10)).toStringAsFixed(1)} KB';
  return '$b B';
}

Map<String, Object?> decodeJsonObj(String json) =>
    (jsonDecode(json) as Map).cast<String, Object?>();
