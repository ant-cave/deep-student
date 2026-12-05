import 'package:flutter/material.dart';

import '../protocol.dart';
import 'data_page_model.dart';

/// B5-data: 数据管理页（上游 data-recovery / L21 data_governance_* 对齐）。
///
/// 读操作（可通）：
/// - data_governance_run_health_check → 数据库健康快照
/// - data_governance_get_backup_list → 备份列表（路径/大小/类型/可恢复）
/// 写操作（按 Host 权限可能被拒，失败**明确标注**不静默）：
/// - data_governance_run_backup（发起备份任务）
/// - data_governance_export_zip（导出 zip——结果路径在服务器侧，移动端
///   仅展示路径，无本地下载通道）
class DataPage extends StatefulWidget {
  final DsProtocolClient? client;
  const DataPage({super.key, this.client});

  @override
  State<DataPage> createState() => _DataPageState();
}

class _DataPageState extends State<DataPage> {
  bool _loading = false;
  String? _error;
  DbHealth? _health;
  List<BackupEntry> _backups = const [];
  // 写操作结果（明确标注区）
  String? _backupJobMsg; // run_backup 结果（成功/失败均记录）
  String? _exportMsg; // export_zip 结果
  bool _writeBusy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final client = widget.client;
    if (client == null) {
      setState(() => _error = '未连接 Host');
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    final health = await client.invoke('data_governance_run_health_check', {});
    final backups = await client.invoke('data_governance_get_backup_list', {});
    if (!mounted) return;
    setState(() {
      _health = health.ok ? decodeDbHealth(health.decoded) : null;
      _backups = backups.ok ? decodeBackupList(backups.decoded) : const [];
      _error = (!health.ok && !backups.ok)
          ? (health.error ?? '数据治理命令不可用')
          : null;
      _loading = false;
    });
  }

  Future<void> _runBackup() async {
    final client = widget.client;
    if (client == null || _writeBusy) return;
    setState(() {
      _writeBusy = true;
      _backupJobMsg = null;
    });
    final res = await client.invoke(
        'data_governance_run_backup', {'backupType': 'full', 'includeAssets': false});
    if (!mounted) return;
    final job = decodeBackupJobStart(res.decoded);
    setState(() {
      _writeBusy = false;
      _backupJobMsg = res.ok
          ? (job != null && job.jobId.isNotEmpty
              ? '✅ 备份任务已发起：${job.jobId}（结果见备份列表）'
              : '✅ 备份命令已接受')
          : '❌ 备份失败：${res.error ?? 'Host 拒绝或不可用'}（写操作）';
    });
    if (res.ok) await _load();
  }

  Future<void> _exportZip() async {
    final client = widget.client;
    if (client == null || _writeBusy) return;
    setState(() {
      _writeBusy = true;
      _exportMsg = null;
    });
    final res = await client.invoke('data_governance_export_zip', {});
    if (!mounted) return;
    String msg;
    if (res.ok) {
      final path = res.decoded is Map
          ? (res.decoded as Map)['path'] ?? (res.decoded as Map)['output_path']
          : null;
      msg = '✅ 导出完成${path is String ? '：服务器路径 $path（移动端无下载通道，需在 Host 侧取文件）' : ''}';
    } else {
      msg = '❌ 导出失败：${res.error ?? 'Host 拒绝或不可用'}（写操作）';
    }
    setState(() {
      _writeBusy = false;
      _exportMsg = msg;
    });
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final h = _health;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // 健康快照
        Text('数据库健康', style: Theme.of(context).textTheme.titleSmall),
        const SizedBox(height: 8),
        Card(
          child: ListTile(
            leading: Icon(
              h == null
                  ? Icons.help_outline
                  : h.overallHealthy
                      ? Icons.check_circle
                      : Icons.warning_amber_rounded,
              color: h == null
                  ? scheme.onSurfaceVariant
                  : h.overallHealthy
                      ? Colors.green
                      : scheme.error,
            ),
            title: h == null
                ? const Text('健康快照不可用')
                : Text(h.overallHealthy ? '全部正常' : '存在异常'),
            subtitle: h == null
                ? null
                : Text(
                    '数据库 ${h.totalDatabases} 个 · 未初始化 ${h.uninitializedCount} · '
                    '待迁移 ${h.hasPendingMigrations ? '有' : '无'}',
                    style: const TextStyle(fontSize: 12),
                  ),
          ),
        ),
        const SizedBox(height: 16),
        // 写操作（明确标注）
        Text('写操作（可能被 Host 拒绝）', style: Theme.of(context).textTheme.titleSmall),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: FilledButton.tonal(
                onPressed: _writeBusy ? null : _runBackup,
                child: Text(_writeBusy ? '执行中…' : '发起备份'),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: FilledButton.tonal(
                onPressed: _writeBusy ? null : _exportZip,
                child: const Text('导出 Zip'),
              ),
            ),
          ],
        ),
        if (_backupJobMsg != null) ...[
          const SizedBox(height: 8),
          Text(_backupJobMsg!, style: const TextStyle(fontSize: 12)),
        ],
        if (_exportMsg != null) ...[
          const SizedBox(height: 4),
          Text(_exportMsg!, style: const TextStyle(fontSize: 12)),
        ],
        const SizedBox(height: 16),
        // 备份列表
        Row(
          children: [
            Expanded(child: Text('备份列表（${_backups.length}）', style: Theme.of(context).textTheme.titleSmall)),
            IconButton(onPressed: _load, icon: const Icon(Icons.refresh, size: 20)),
          ],
        ),
        const SizedBox(height: 4),
        if (_loading)
          const Center(child: Padding(padding: EdgeInsets.all(24), child: CircularProgressIndicator()))
        else if (_error != null)
          Text(_error!, style: TextStyle(color: scheme.error, fontSize: 13))
        else if (_backups.isEmpty)
          Text('暂无备份文件', style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 13))
        else
          for (final b in _backups)
            Card(
              child: ListTile(
                leading: Icon(
                  b.restorable ? Icons.restore : Icons.block_outlined,
                  color: b.restorable ? scheme.primary : scheme.onSurfaceVariant,
                ),
                title: Text(b.fileName, maxLines: 1, overflow: TextOverflow.ellipsis),
                subtitle: Text(
                  '${b.createdAt.isNotEmpty ? b.createdAt : '时间未知'} · '
                  '${formatBytes(b.size)} · ${b.backupType} · ${b.restorable ? '可恢复' : '不可恢复'}',
                  style: const TextStyle(fontSize: 12),
                ),
              ),
            ),
        const SizedBox(height: 24),
        Text(
          '注：恢复/删除备份、导入 zip 等破坏性写操作未在本页开放（移动端风险高），'
          '如需请在上游桌面端操作。',
          style: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant),
        ),
      ],
    );
  }
}
