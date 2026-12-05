// settings_writeops.dart — 设置页写操作数据模型（数据治理 + API 配置写链路）
// 协议出处（上游只读精读 + 真机实测）:
// - contracts/ipc/L21-backup-governance.json:
//   data_governance_run_backup(backupType?, baseVersion?, includeAssets?) -> BackupJobStartResponse
//   data_governance_get_backup_list() -> BackupInfoResponse[]
//     BackupInfoResponse required: path, created_at, size, backup_type,
//     recovery_kind, restorable, databases[]
//   data_governance_verify_backup(backupId) -> BackupVerifyResponse
//     {is_valid, checksum_match, databases_verified[], errors[]}
//   data_governance_delete_backup(backupId) -> bool（危险，需确认）
//   data_governance_restore_backup(backupId, restoreAssets?) -> BackupJobStartResponse（危险，需确认）
//   data_governance_import_zip(zipPath, backupId?, password?, ...) -> ?（危险，需确认）
//   data_governance_backup_and_export_zip(outputPath, compressionLevel?, addToBackupList?) -> ?
//   data_governance_get_audit_logs(operationType?, status?, limit?, offset?)
//     -> {logs: [{id,timestamp,operation_type,target,status,duration_ms,error_message}]}
//   data_governance_cleanup_audit_logs(...)（危险，需确认）
// - contracts/ipc/L02-llm-manager.json（写命令，全量回传语义）:
//   get_api_configurations() -> ApiConfig[]（47 required 字段）
//   save_api_configurations(configs: ApiConfig__De[]) -> null
//   get_vendor_configs() -> VendorConfig[]（18 required 字段）
//   save_vendor_configs(configs: VendorConfig__De[]) -> null
//   test_api_connection(apiKey, apiBase, apiProtocol?, ...) -> ?
//   restore_default_api_configs() -> string（危险，需确认）
// - 写路径设计：ApiConfig 字段过多（47 required），凭空构造会被 serde 拒绝 →
//   「get 读回 → 本地改单项 → save 全量回传」。e2e 实测读回样例
//   b3-echo-config（camelCase 字段名与契约一致）。
// - 真机实测：audit logs 返回 {logs:[...]} 包装对象；backup_list 初始为空数组。
class BackupInfo {
  final String path;
  final String createdAt;
  final int size;
  final String backupType;
  final String recoveryKind;
  final bool restorable;
  final List<String> databases;

  const BackupInfo({
    required this.path,
    required this.createdAt,
    required this.size,
    required this.backupType,
    required this.recoveryKind,
    required this.restorable,
    required this.databases,
  });

  factory BackupInfo.fromJson(Object? j) {
    final m = (j as Map?)?.cast<String, Object?>() ?? const {};
    return BackupInfo(
      path: (m['path'] ?? '') as String,
      createdAt: (m['created_at'] ?? '') as String,
      size: m['size'] is int ? m['size'] as int : 0,
      backupType: (m['backup_type'] ?? '') as String,
      recoveryKind: (m['recovery_kind'] ?? '') as String,
      restorable: m['restorable'] == true,
      databases: ((m['databases'] as List?) ?? const [])
          .map((e) => e is String ? e : '$e')
          .toList(),
    );
  }

  String get fileName => path.split(RegExp(r'[/\\]')).last;
  String get sizeLabel => size >= 1024 * 1024
      ? '${(size / 1024 / 1024).toStringAsFixed(1)} MB'
      : '${(size / 1024).toStringAsFixed(1)} KB';
}

class AuditLog {
  final String id;
  final String timestamp;
  final String operationType;
  final String target;
  final String status;
  final int? durationMs;
  final String? errorMessage;

  const AuditLog({
    required this.id,
    required this.timestamp,
    required this.operationType,
    required this.target,
    required this.status,
    this.durationMs,
    this.errorMessage,
  });

  factory AuditLog.fromJson(Object? j) {
    final m = (j as Map?)?.cast<String, Object?>() ?? const {};
    return AuditLog(
      id: (m['id'] ?? '') as String,
      timestamp: (m['timestamp'] ?? '') as String,
      operationType: (m['operation_type'] ?? '') as String,
      target: (m['target'] ?? '') as String,
      status: (m['status'] ?? '') as String,
      durationMs: m['duration_ms'] is int ? m['duration_ms'] as int : null,
      errorMessage: m['error_message'] as String?,
    );
  }
}

/// audit logs 响应：实测 {logs:[...]} 包装；兼容裸数组
List<AuditLog> parseAuditLogs(Object? decoded) {
  Object? list;
  if (decoded is Map) {
    list = decoded['logs'] ?? decoded['items'] ?? const [];
  } else if (decoded is List) {
    list = decoded;
  }
  return (list as List? ?? const []).map((e) => AuditLog.fromJson(e)).toList();
}

List<BackupInfo> parseBackupList(Object? decoded) => (decoded as List? ?? const [])
    .whereType<Map>()
    .map((e) => BackupInfo.fromJson(e))
    .toList();

/// BackupJobStartResponse
class BackupJobStart {
  final String jobId;
  final String kind;
  final String status;
  final String message;

  const BackupJobStart({
    required this.jobId,
    required this.kind,
    required this.status,
    required this.message,
  });

  factory BackupJobStart.fromJson(Object? j) {
    final m = (j as Map?)?.cast<String, Object?>() ?? const {};
    return BackupJobStart(
      jobId: (m['job_id'] ?? '') as String,
      kind: (m['kind'] ?? '') as String,
      status: (m['status'] ?? '') as String,
      message: (m['message'] ?? '') as String,
    );
  }
}

BackupJobStart? parseBackupJobStart(Object? decoded) =>
    decoded is Map ? BackupJobStart.fromJson(decoded) : null;

/// data_governance_run_backup 请求（optional 全部可省）
Map<String, Object?> buildRunBackupRequest({
  String? backupType,
  bool? includeAssets,
}) {
  final m = <String, Object?>{};
  if (backupType != null && backupType.isNotEmpty) m['backupType'] = backupType;
  if (includeAssets != null) m['includeAssets'] = includeAssets;
  return m;
}

// ── API 配置写链路（L02）──

/// 读回→改单项→全量回传：修改 API Key / baseUrl / enabled
/// configs 为 get_api_configurations 读回的原始 List<Map>
List<Map<String, Object?>> patchApiConfigs(
    Object? decoded, String configId, Map<String, Object?> changes) {
  final list = (decoded as List? ?? const [])
      .map((e) => (e as Map).cast<String, Object?>())
      .map((m) => Map<String, Object?>.from(m))
      .toList();
  for (final m in list) {
    if (m['id'] == configId) {
      m.addAll(changes);
      break;
    }
  }
  return list;
}

/// 新增厂商配置（VendorConfig 18 required 全量构造）
Map<String, Object?> buildNewVendorConfig({
  required String id,
  required String name,
  required String baseUrl,
  required String apiKey,
  String providerType = 'general',
  String authMode = 'bearer',
  String apiProtocol = 'openai_chat_completions',
}) =>
    {
      'id': id,
      'name': name,
      'providerType': providerType,
      'authMode': authMode,
      'apiProtocol': apiProtocol,
      'supportsOpenaiResponses': false,
      'baseUrl': baseUrl,
      'apiKey': apiKey,
      'apiKeys': apiKey.isEmpty ? <String>[] : [apiKey],
      'headers': <String, Object?>{},
      'rateLimitPerMinute': 0,
      'defaultTimeoutMs': 60000,
      'notes': '',
      'isBuiltin': false,
      'isReadOnly': false,
      'sortOrder': 0,
      'maxTokensLimit': 0,
      'websiteUrl': '',
    };

/// 新增 API 配置（ApiConfig 47 required 全量构造，含 enablePromptCacheKey 可选）
Map<String, Object?> buildNewApiConfig({
  required String id,
  required String name,
  required String vendorId,
  required String vendorName,
  required String baseUrl,
  required String apiKey,
  required String model,
  String providerType = 'general',
  String authMode = 'bearer',
  String apiProtocol = 'openai_chat_completions',
}) =>
    {
      'id': id,
      'name': name,
      'vendorId': vendorId,
      'vendorName': vendorName,
      'providerType': providerType,
      'providerScope': 'general',
      'authMode': authMode,
      'apiProtocol': apiProtocol,
      'supportsOpenaiResponses': false,
      'apiKey': apiKey,
      'baseUrl': baseUrl,
      'model': model,
      'isMultimodal': false,
      'isReasoning': false,
      'isEmbedding': false,
      'isReranker': false,
      'isImageGeneration': false,
      'enabled': true,
      'modelAdapter': 'general',
      'maxOutputTokens': 4096,
      'temperature': null,
      'supportsTools': false,
      'geminiApiVersion': '',
      'isBuiltin': false,
      'isReadOnly': false,
      'reasoningEffort': '',
      'reasoningMode': '',
      'thinkingEnabled': false,
      'thinkingBudget': 0,
      'includeThoughts': false,
      'minP': null,
      'topK': null,
      'enableThinking': false,
      'supportsReasoning': false,
      'headers': <String, Object?>{},
      'topPOverride': null,
      'frequencyPenaltyOverride': null,
      'presencePenaltyOverride': null,
      'repetitionPenalty': null,
      'reasoningSplit': '',
      'effort': '',
      'verbosity': '',
      'isFavorite': false,
      'maxTokensLimit': 0,
      'contextWindow': 0,
      'extraBody': <String, Object?>{},
      'resolvedAdapterId': 'general',
    };

/// test_api_connection 请求
Map<String, Object?> buildTestConnectionRequest({
  required String apiKey,
  required String apiBase,
  String? apiProtocol,
}) {
  final m = <String, Object?>{'apiKey': apiKey, 'apiBase': apiBase};
  if (apiProtocol != null && apiProtocol.isNotEmpty) {
    m['apiProtocol'] = apiProtocol;
  }
  return m;
}

/// 危险操作清单（UI 确认弹窗 + e2e 覆盖判断）
const kDangerousWriteOps = {
  'data_governance_restore_backup': '恢复备份会覆盖当前全部数据库',
  'data_governance_import_zip': '导入 ZIP 会覆盖同 ID 备份数据',
  'data_governance_delete_backup': '删除备份不可恢复',
  'data_governance_purge_all_data': '清空全部数据，不可逆',
  'data_governance_cleanup_audit_logs': '清理审计日志不可恢复',
  'restore_default_api_configs': '恢复默认会覆盖全部 API 配置',
};
