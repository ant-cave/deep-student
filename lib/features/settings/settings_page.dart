// settings_page.dart — 设置全量页（上游 Settings.tsx 移动形态收敛）
// tab 分组出处 src/features/settings/components/useSettingsNavigation.tsx sidebarNavGroups。
// 读操作全部走真实协议；复杂写操作（改 API key/跑同步/备份恢复）显式标注不在此页落库。
import 'package:flutter/material.dart';

import '../../protocol.dart';
import 'settings_model.dart';

enum SettingsTab { apis, models, sync, governance, about }

class SettingsDeepPage extends StatefulWidget {
  final DsProtocolClient? client;
  const SettingsDeepPage({super.key, this.client});

  @override
  State<SettingsDeepPage> createState() => _SettingsDeepPageState();
}

class _SettingsDeepPageState extends State<SettingsDeepPage> {
  SettingsTab _tab = SettingsTab.apis;
  bool _loading = false;
  String? _error;
  List<ApiConfig> _apis = [];
  List<VendorConfig> _vendors = [];
  ModelAssignments? _assignments;
  SyncStatus? _sync;
  DatabaseStatus? _db;
  String? _deviceId;

  DsProtocolClient? get _client => widget.client;

  @override
  void initState() {
    super.initState();
    _loadAll();
  }

  Future<void> _loadAll() async {
    final client = _client;
    if (client == null) {
      setState(() => _error = '未连接 Host');
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    // L02：API 配置 / 厂商 / 模型槽位
    try {
      final r = await client.invoke('get_api_configurations', {});
      if (r.ok && mounted) setState(() => _apis = parseApiConfigs(r.decoded));
    } catch (e) {
      _setError('get_api_configurations: $e');
    }
    try {
      final r = await client.invoke('get_vendor_configs', {});
      if (r.ok && mounted) setState(() => _vendors = parseVendorConfigs(r.decoded));
    } catch (e) {
      _setError('get_vendor_configs: $e');
    }
    try {
      final r = await client.invoke('get_model_assignments', {});
      if (r.ok && r.decoded is Map && mounted) {
        setState(() => _assignments = ModelAssignments.fromJson(r.decoded));
      }
    } catch (e) {
      _setError('get_model_assignments: $e');
    }
    // L20/L21/L23：同步 / 数据库 / 设备
    try {
      final r = await client.invoke('data_governance_get_sync_status', {});
      if (r.ok && mounted) setState(() => _sync = SyncStatus.fromJson(r.decoded));
    } catch (_) {}
    try {
      final r = await client.invoke('data_governance_get_database_status', {'databaseId': 'vfs'});
      if (r.ok && mounted) setState(() => _db = DatabaseStatus.fromJson(r.decoded));
    } catch (_) {}
    try {
      final r = await client.invoke('cloud_sync_get_device_id', {});
      if (r.ok && r.decoded is String && mounted) {
        setState(() => _deviceId = r.decoded as String);
      } else if (r.ok && r.decoded is Map && mounted) {
        setState(() => _deviceId =
            ((r.decoded as Map)['deviceId'] ?? (r.decoded as Map)['device_id']) as String?);
      }
    } catch (_) {}
    if (mounted) setState(() => _loading = false);
  }

  void _setError(String msg) {
    // 多命令聚合加载：只保留首个错误提示，避免刷屏
    _error ??= msg;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('设置')),
      body: Column(children: [
        if (_error != null)
          Padding(
              padding: const EdgeInsets.all(6),
              child: Text(_error!,
                  style: const TextStyle(color: Colors.red, fontSize: 11))),
        if (_loading) const LinearProgressIndicator(minHeight: 2),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          child: Wrap(
            spacing: 6,
            children: SettingsTab.values.map((t) {
              final label = switch (t) {
                SettingsTab.apis => 'API 配置',
                SettingsTab.models => '模型分配',
                SettingsTab.sync => '同步',
                SettingsTab.governance => '数据治理',
                SettingsTab.about => '关于',
              };
              return ChoiceChip(
                label: Text(label),
                selected: _tab == t,
                onSelected: (_) => setState(() => _tab = t),
              );
            }).toList(),
          ),
        ),
        Expanded(child: _body()),
      ]),
    );
  }

  Widget _body() {
    switch (_tab) {
      case SettingsTab.apis:
        return _apisTab();
      case SettingsTab.models:
        return _modelsTab();
      case SettingsTab.sync:
        return _syncTab();
      case SettingsTab.governance:
        return _governanceTab();
      case SettingsTab.about:
        return _aboutTab();
    }
  }

  Widget _apisTab() => RefreshIndicator(
        onRefresh: _loadAll,
        child: ListView(padding: const EdgeInsets.all(12), children: [
          const ListTile(
              dense: true,
              title: Text('API 配置（get_api_configurations）'),
              subtitle: Text('修改密钥/新增厂商为复杂写操作，此处只读展示')),
          for (final a in _apis)
            Card(
              child: ListTile(
                title: Text(a.name),
                subtitle: Text(
                    [a.vendorName, a.providerType, a.apiProtocol, a.model]
                        .whereType<String>()
                        .where((s) => s.isNotEmpty)
                        .join(' · ')),
                trailing: Icon(a.enabled ? Icons.check_circle : Icons.pause_circle,
                    color: a.enabled ? Colors.green : Colors.grey),
              ),
            ),
          if (_apis.isEmpty) const ListTile(title: Text('无 API 配置')),
          const Divider(height: 24),
          const ListTile(dense: true, title: Text('厂商（get_vendor_configs）')),
          for (final v in _vendors)
            Card(
              child: ListTile(
                title: Text(v.name),
                subtitle: Text([v.providerType, v.baseUrl].whereType<String>().join('\n')),
                trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                  if (v.isBuiltin) const Chip(label: Text('内置'), visualDensity: VisualDensity.compact),
                  if (v.isReadOnly) const Chip(label: Text('只读'), visualDensity: VisualDensity.compact),
                ]),
              ),
            ),
          if (_vendors.isEmpty) const ListTile(title: Text('无厂商配置')),
        ]),
      );

  Widget _modelsTab() => ListView(padding: const EdgeInsets.all(12), children: [
        const ListTile(
            dense: true,
            title: Text('模型槽位分配（get_model_assignments）'),
            subtitle: Text('改槽位走 save_model_assignments（写操作，此处只读展示）')),
        if (_assignments == null)
          const ListTile(title: Text('加载失败或无数据'))
        else
          for (final entry in kModelSlotLabels.entries)
            Card(
              child: ListTile(
                title: Text(entry.value),
                subtitle: Text(entry.key),
                trailing: Text(_assignments!.slot(entry.key) ?? '未分配',
                    style: const TextStyle(fontSize: 12)),
              ),
            ),
      ]);

  Widget _syncTab() => ListView(padding: const EdgeInsets.all(12), children: [
        ListTile(
            title: const Text('设备 ID'),
            subtitle: Text(_deviceId ?? '—')),
        ListTile(
            title: const Text('同步状态（data_governance_get_sync_status）'),
            subtitle: Text('状态: ${_sync?.state ?? '—'} · 待同步: ${_sync?.pendingCount ?? '—'}'
                ' · 隔离: ${_sync?.quarantinedCount ?? '—'}\n上次: ${_sync?.lastSyncAt ?? '—'}')),
        const ListTile(
            dense: true,
            subtitle: Text('「立即同步」(data_governance_run_sync) 与配对码为复杂写操作，待后续批次接入')),
      ]);

  Widget _governanceTab() => ListView(padding: const EdgeInsets.all(12), children: [
        ListTile(
            title: const Text('数据库状态（data_governance_get_database_status）'),
            subtitle: Text(
                '表 ${_db?.tableCount ?? '—'} · 行 ${_db?.rowCount ?? '—'} · 大小 ${fmtBytes(_db?.sizeBytes)}')),
        const ListTile(
            dense: true,
            subtitle: Text('备份/恢复/审计日志（L21 data_governance_backup_* / get_audit_logs）为复杂写操作，待后续批次接入')),
      ]);

  Widget _aboutTab() => FutureBuilder<InvokeResult>(
        future: _client?.invoke('plugin:app|version', {}),
        builder: (context, snap) => ListView(padding: const EdgeInsets.all(12), children: [
          ListTile(
              title: const Text('Host 版本'),
              subtitle: Text(snap.data?.ok == true
                  ? '${snap.data?.decoded}'
                  : '—')),
          const ListTile(title: Text('客户端'), subtitle: Text('DeepStudent Flutter (B7-settings)')),
        ]),
      );
}
