// settings_writeops_page.dart — 设置页写操作区块（数据治理 + API 配置写链路）
// 上游出处: 设置页对应上游 src/features/settings + data-governance 面板；
// 协议出处见 settings_writeops.dart 头注释（L21 + L02）。
// 设计：作为独立区块组件，供集成代理嵌入设置页（不碰 lib/app/ 与 pages.dart）。
// 危险操作（恢复/删除/导入/恢复默认）均有确认弹窗（kDangerousWriteOps 文案）。
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';

import '../../protocol.dart';
import 'settings_writeops.dart';

class SettingsWriteOpsSection extends StatefulWidget {
  final DsProtocolClient? client;
  const SettingsWriteOpsSection({super.key, this.client});

  @override
  State<SettingsWriteOpsSection> createState() => _SettingsWriteOpsSectionState();
}

class _SettingsWriteOpsSectionState extends State<SettingsWriteOpsSection> {
  bool _busy = false;
  String? _lastResult;
  List<BackupInfo> _backups = [];
  List<AuditLog> _auditLogs = [];
  List<Map<String, Object?>> _apiConfigs = [];
  List<Map<String, Object?>> _vendorConfigs = [];

  @override
  void initState() {
    super.initState();
    _refreshAll();
  }

  Future<InvokeResult?> _try(String cmd, Object? args) async {
    final c = widget.client;
    if (c == null) return null;
    try {
      return await c.invoke(cmd, args);
    } catch (e) {
      return InvokeResult.failure('$e');
    }
  }

  Future<void> _refreshAll() async {
    setState(() => _busy = true);
    final rs = await Future.wait([
      _try('data_governance_get_backup_list', {}),
      _try('data_governance_get_audit_logs', {'limit': 50}),
      _try('get_api_configurations', {}),
      _try('get_vendor_configs', {}),
    ]);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _backups = rs[0]?.ok == true ? parseBackupList(rs[0]!.decoded) : _backups;
      _auditLogs = rs[1]?.ok == true ? parseAuditLogs(rs[1]!.decoded) : _auditLogs;
      _apiConfigs = rs[2]?.ok == true
          ? (rs[2]!.decoded as List? ?? const [])
              .map((e) => (e as Map).cast<String, Object?>())
              .toList()
          : _apiConfigs;
      _vendorConfigs = rs[3]?.ok == true
          ? (rs[3]!.decoded as List? ?? const [])
              .map((e) => (e as Map).cast<String, Object?>())
              .toList()
          : _vendorConfigs;
    });
  }

  void _toast(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  /// 危险操作确认弹窗；返回 true 才继续
  Future<bool> _confirmDangerous(String cmd, {String? extra}) async {
    final reason = kDangerousWriteOps[cmd] ?? '该操作有风险';
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('⚠ 危险操作确认'),
        content: Text('$reason${extra == null ? '' : '\n$extra'}\n\n确定继续？'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('取消')),
          FilledButton(
              style: FilledButton.styleFrom(backgroundColor: Colors.red),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('确认执行')),
        ],
      ),
    );
    return ok == true;
  }

  // ── 数据治理写操作 ──

  Future<void> _runBackup() async {
    setState(() => _busy = true);
    final res = await _try('data_governance_run_backup',
        {'request': buildRunBackupRequest(includeAssets: false)});
    setState(() => _busy = false);
    final job = res?.ok == true ? parseBackupJobStart(res!.decoded) : null;
    _toast(res?.ok == true
        ? '备份任务已启动: ${job?.jobId ?? ''} (${job?.status ?? ''})'
        : '备份失败: ${res?.error}');
    // 轮询一次备份列表确认落盘
    await Future.delayed(const Duration(seconds: 2));
    final listRes = await _try('data_governance_get_backup_list', {});
    if (mounted && listRes?.ok == true) {
      setState(() => _backups = parseBackupList(listRes!.decoded));
    }
  }

  Future<void> _verifyBackup(BackupInfo b) async {
    setState(() => _busy = true);
    final res = await _try('data_governance_verify_backup',
        {'backupId': b.fileName});
    setState(() => _busy = false);
    if (res?.ok == true && res!.decoded is Map) {
      final m = (res.decoded as Map).cast<String, Object?>();
      _toast('校验: valid=${m['is_valid']} checksum=${m['checksum_match']}');
    } else {
      _toast('校验失败: ${res?.error}');
    }
  }

  Future<void> _deleteBackup(BackupInfo b) async {
    if (!await _confirmDangerous('data_governance_delete_backup',
        extra: '备份: ${b.fileName}')) {
      return;
    }
    setState(() => _busy = true);
    final res = await _try('data_governance_delete_backup',
        {'backupId': b.fileName});
    setState(() => _busy = false);
    _toast(res?.ok == true ? '已删除 ${b.fileName}' : '删除失败: ${res?.error}');
    if (res?.ok == true) _refreshAll();
  }

  Future<void> _restoreBackup(BackupInfo b) async {
    if (!await _confirmDangerous('data_governance_restore_backup',
        extra: '备份: ${b.fileName}（恢复会覆盖当前数据库）')) {
      return;
    }
    setState(() => _busy = true);
    final res = await _try('data_governance_restore_backup',
        {'backupId': b.fileName, 'restoreAssets': false});
    setState(() => _busy = false);
    final job = res?.ok == true ? parseBackupJobStart(res!.decoded) : null;
    _toast(res?.ok == true
        ? '恢复任务已启动: ${job?.jobId ?? ''} (${job?.status ?? ''})'
        : '恢复失败: ${res?.error}');
  }

  Future<void> _importZip() async {
    final path = await _promptText('导入 ZIP 备份', '输入 zip 文件绝对路径');
    if (path == null || path.isEmpty) return;
    if (!await _confirmDangerous('data_governance_import_zip', extra: path)) return;
    if (!File(path).existsSync()) {
      _toast('文件不存在: $path');
      return;
    }
    setState(() => _busy = true);
    final res = await _try('data_governance_import_zip', {'zipPath': path});
    setState(() => _busy = false);
    _toast(res?.ok == true ? 'ZIP 导入成功' : '导入失败: ${res?.error}');
    if (res?.ok == true) _refreshAll();
  }

  // ── API 配置写操作 ──

  Future<void> _editApiKey(Map<String, Object?> cfg) async {
    final cur = (cfg['apiKey'] ?? '') as String;
    final masked = cur.length > 4
        ? '${cur.substring(0, 2)}****${cur.substring(cur.length - 2)}'
        : (cur.isEmpty ? '（空）' : '****');
    final v = await _promptText('修改密钥 — ${cfg['name']}', '当前: $masked\n输入新 API Key（留空取消）');
    if (v == null || v.isEmpty) return;
    setState(() => _busy = true);
    // get 读回 → 改单项 → save 全量回传
    final getRes = await _try('get_api_configurations', {});
    if (getRes?.ok != true) {
      setState(() => _busy = false);
      _toast('读回失败: ${getRes?.error}');
      return;
    }
    final patched = patchApiConfigs(getRes!.decoded, cfg['id'] as String, {'apiKey': v});
    final saveRes = await _try('save_api_configurations', {'configs': patched});
    setState(() => _busy = false);
    _toast(saveRes?.ok == true ? '密钥已保存' : '保存失败: ${saveRes?.error}');
    if (saveRes?.ok == true) _refreshAll();
  }

  Future<void> _addVendor() async {
    final name = await _promptText('新增厂商', '厂商名称');
    if (name == null || name.trim().isEmpty) return;
    final base = await _promptText('新增厂商', 'Base URL');
    if (base == null || base.trim().isEmpty) return;
    final key = await _promptText('新增厂商', 'API Key（可留空）') ?? '';
    final vid = 'vendor_${DateTime.now().millisecondsSinceEpoch}';
    final vendor = buildNewVendorConfig(id: vid, name: name.trim(), baseUrl: base.trim(), apiKey: key);
    setState(() => _busy = true);
    final getRes = await _try('get_vendor_configs', {});
    if (getRes?.ok != true) {
      setState(() => _busy = false);
      _toast('读回厂商失败: ${getRes?.error}');
      return;
    }
    final merged = [
      ...(getRes!.decoded as List? ?? const [])
          .map((e) => (e as Map).cast<String, Object?>()),
      vendor,
    ];
    final saveRes = await _try('save_vendor_configs', {'configs': merged});
    setState(() => _busy = false);
    _toast(saveRes?.ok == true ? '厂商已新增: ${name.trim()}' : '新增失败: ${saveRes?.error}');
    if (saveRes?.ok == true) _refreshAll();
  }

  Future<void> _addApiConfig() async {
    final name = await _promptText('新增 API 配置', '配置名称');
    if (name == null || name.trim().isEmpty) return;
    final model = await _promptText('新增 API 配置', '模型名');
    if (model == null || model.trim().isEmpty) return;
    if (_vendorConfigs.isEmpty) {
      _toast('请先新增厂商');
      return;
    }
    final vendor = _vendorConfigs.first;
    final cid = 'cfg_${DateTime.now().millisecondsSinceEpoch}';
    final cfg = buildNewApiConfig(
      id: cid,
      name: name.trim(),
      vendorId: vendor['id'] as String? ?? '',
      vendorName: vendor['name'] as String? ?? '',
      baseUrl: (vendor['baseUrl'] ?? '') as String,
      apiKey: (vendor['apiKey'] ?? '') as String,
      model: model.trim(),
    );
    setState(() => _busy = true);
    final getRes = await _try('get_api_configurations', {});
    if (getRes?.ok != true) {
      setState(() => _busy = false);
      _toast('读回失败: ${getRes?.error}');
      return;
    }
    final merged = [
      ...(getRes!.decoded as List? ?? const [])
          .map((e) => (e as Map).cast<String, Object?>()),
      cfg,
    ];
    final saveRes = await _try('save_api_configurations', {'configs': merged});
    setState(() => _busy = false);
    _toast(saveRes?.ok == true ? 'API 配置已新增: ${name.trim()}' : '新增失败: ${saveRes?.error}');
    if (saveRes?.ok == true) _refreshAll();
  }

  Future<void> _testConnection(Map<String, Object?> cfg) async {
    setState(() => _busy = true);
    final res = await _try('test_api_connection', {
      'request': buildTestConnectionRequest(
        apiKey: (cfg['apiKey'] ?? '') as String,
        apiBase: (cfg['baseUrl'] ?? '') as String,
        apiProtocol: (cfg['apiProtocol'] ?? '') as String,
      )
    });
    setState(() => _busy = false);
    _toast(res?.ok == true ? '连接测试: ${jsonEncode(res!.decoded).substring(0, jsonEncode(res.decoded).length.clamp(0, 120))}' : '测试失败: ${res?.error}');
  }

  Future<void> _restoreDefaultConfigs() async {
    if (!await _confirmDangerous('restore_default_api_configs')) return;
    setState(() => _busy = true);
    final res = await _try('restore_default_api_configs', {});
    setState(() => _busy = false);
    _toast(res?.ok == true ? '已恢复默认 API 配置' : '失败: ${res?.error}');
    if (res?.ok == true) _refreshAll();
  }

  Future<String?> _promptText(String title, String hint) async {
    final ctl = TextEditingController();
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: TextField(
          controller: ctl,
          decoration: InputDecoration(hintText: hint),
          autofocus: true,
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('取消')),
          FilledButton(onPressed: () => Navigator.pop(ctx, ctl.text), child: const Text('确定')),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Expanded(child: Text('数据治理（写操作）', style: Theme.of(context).textTheme.titleSmall)),
        IconButton(onPressed: _busy ? null : _refreshAll, icon: const Icon(Icons.refresh, size: 18)),
      ]),
      Wrap(spacing: 8, children: [
        FilledButton.tonal(onPressed: _busy ? null : _runBackup, child: const Text('立即备份')),
        FilledButton.tonal(onPressed: _busy ? null : _importZip, child: const Text('导入 ZIP')),
      ]),
      const SizedBox(height: 4),
      if (_backups.isEmpty)
        const Text('暂无备份文件', style: TextStyle(fontSize: 12, color: Colors.grey))
      else
        ..._backups.map((b) => ListTile(
              dense: true,
              leading: const Icon(Icons.backup, size: 18),
              title: Text(b.fileName, style: const TextStyle(fontSize: 13)),
              subtitle: Text(
                  '${b.createdAt} · ${b.sizeLabel} · ${b.backupType} · ${b.restorable ? "可恢复" : "不可恢复"}',
                  style: const TextStyle(fontSize: 11)),
              trailing: PopupMenuButton<String>(
                onSelected: (v) => switch (v) {
                  'verify' => _verifyBackup(b),
                  'restore' => _restoreBackup(b),
                  'delete' => _deleteBackup(b),
                  _ => null,
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'verify', child: Text('校验')),
                  PopupMenuItem(value: 'restore', child: Text('恢复（危险）')),
                  PopupMenuItem(value: 'delete', child: Text('删除（危险）')),
                ],
              ),
            )),
      const Divider(height: 24),
      Text('审计日志（${_auditLogs.length} 条）', style: Theme.of(context).textTheme.titleSmall),
      const SizedBox(height: 4),
      if (_auditLogs.isEmpty)
        const Text('暂无日志', style: TextStyle(fontSize: 12, color: Colors.grey))
      else
        ..._auditLogs.take(8).map((l) => ListTile(
              dense: true,
              leading: Icon(
                  l.status == 'Completed' ? Icons.check_circle : Icons.error,
                  size: 16,
                  color: l.status == 'Completed' ? Colors.green : Colors.red),
              title: Text('${l.operationType} · ${l.target}',
                  style: const TextStyle(fontSize: 12)),
              subtitle: Text(
                  '${l.timestamp}${l.durationMs != null ? " · ${l.durationMs}ms" : ""}'
                  '${l.errorMessage != null ? " · ⚠ ${l.errorMessage}" : ""}',
                  style: const TextStyle(fontSize: 10), overflow: TextOverflow.ellipsis),
            )),
      const Divider(height: 24),
      Row(children: [
        Expanded(child: Text('API 配置（写操作）', style: Theme.of(context).textTheme.titleSmall)),
        TextButton(
            onPressed: _busy ? null : _restoreDefaultConfigs,
            child: const Text('恢复默认（危险）',
                style: TextStyle(color: Colors.red, fontSize: 12))),
      ]),
      Wrap(spacing: 8, children: [
        FilledButton.tonal(onPressed: _busy ? null : _addVendor, child: const Text('新增厂商')),
        FilledButton.tonal(onPressed: _busy ? null : _addApiConfig, child: const Text('新增配置')),
      ]),
      const SizedBox(height: 4),
      ..._apiConfigs.map((cfg) => ListTile(
            dense: true,
            leading: Icon(
                (cfg['enabled'] == true) ? Icons.toggle_on : Icons.toggle_off,
                color: cfg['enabled'] == true ? Colors.green : Colors.grey),
            title: Text('${cfg['name']} · ${cfg['model']}',
                style: const TextStyle(fontSize: 13), overflow: TextOverflow.ellipsis),
            subtitle: Text('${cfg['baseUrl']}',
                style: const TextStyle(fontSize: 11), overflow: TextOverflow.ellipsis),
            trailing: Wrap(spacing: 4, children: [
              IconButton(
                  icon: const Icon(Icons.key, size: 18),
                  tooltip: '修改密钥',
                  onPressed: _busy ? null : () => _editApiKey(cfg)),
              IconButton(
                  icon: const Icon(Icons.network_check, size: 18),
                  tooltip: '测试连接',
                  onPressed: _busy ? null : () => _testConnection(cfg)),
            ]),
          )),
      if (_lastResult != null)
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text(_lastResult!, style: const TextStyle(fontSize: 11)),
        ),
    ]);
  }
}
