/// B5-data: 数据治理模型（L21 契约 data_governance_* 命令的纯函数解析）。
library;

/// 备份条目（BackupInfoResponse，snake_case 原样）。
class BackupEntry {
  final String path;
  final String createdAt;
  final int size;
  final String backupType;
  final String recoveryKind;
  final bool restorable;
  final List<String> databases;

  BackupEntry({
    required this.path,
    required this.createdAt,
    required this.size,
    required this.backupType,
    required this.recoveryKind,
    required this.restorable,
    required this.databases,
  });

  factory BackupEntry.fromJson(Map json) => BackupEntry(
        path: json['path'] as String? ?? '',
        createdAt: json['created_at'] as String? ?? '',
        size: json['size'] is int ? json['size'] as int : 0,
        backupType: json['backup_type'] as String? ?? '',
        recoveryKind: json['recovery_kind'] as String? ?? '',
        restorable: json['restorable'] == true,
        databases: json['databases'] is List
            ? (json['databases'] as List).whereType<String>().toList()
            : const [],
      );

  String get fileName =>
      path.contains('/') ? path.substring(path.lastIndexOf('/') + 1) : path;
}

List<BackupEntry> decodeBackupList(Object? decoded) {
  final List raw;
  if (decoded is List) {
    raw = decoded;
  } else if (decoded is Map && decoded['backups'] is List) {
    raw = decoded['backups'] as List;
  } else {
    return const [];
  }
  return raw
      .whereType<Map>()
      .map(BackupEntry.fromJson)
      .where((b) => b.path.isNotEmpty)
      .toList();
}

/// 健康检查结果（HealthCheckResponse 子集）。
class DbHealth {
  final bool overallHealthy;
  final int totalDatabases;
  final int uninitializedCount;
  final bool hasPendingMigrations;
  final String checkedAt;

  DbHealth({
    required this.overallHealthy,
    required this.totalDatabases,
    required this.uninitializedCount,
    required this.hasPendingMigrations,
    required this.checkedAt,
  });

  factory DbHealth.fromJson(Map json) => DbHealth(
        overallHealthy: json['overall_healthy'] == true,
        totalDatabases: json['total_databases'] is int ? json['total_databases'] as int : 0,
        uninitializedCount:
            json['uninitialized_count'] is int ? json['uninitialized_count'] as int : 0,
        hasPendingMigrations: json['has_pending_migrations'] == true,
        checkedAt: json['checked_at'] as String? ?? '',
      );
}

DbHealth? decodeDbHealth(Object? decoded) =>
    decoded is Map ? DbHealth.fromJson(decoded) : null;

/// 备份任务启动（BackupJobStartResponse 子集）。
class BackupJobStart {
  final String jobId;
  final String kind;

  BackupJobStart({required this.jobId, required this.kind});

  factory BackupJobStart.fromJson(Map json) => BackupJobStart(
        jobId: json['job_id'] as String? ?? '',
        kind: json['kind'] as String? ?? '',
      );
}

BackupJobStart? decodeBackupJobStart(Object? decoded) =>
    decoded is Map ? BackupJobStart.fromJson(decoded) : null;

String formatBytes(int bytes) {
  if (bytes < 1024) return '$bytes B';
  final kb = bytes / 1024;
  if (kb < 1024) return '${kb.toStringAsFixed(1)} KB';
  final mb = kb / 1024;
  if (mb < 1024) return '${mb.toStringAsFixed(1)} MB';
  return '${(mb / 1024).toStringAsFixed(2)} GB';
}
