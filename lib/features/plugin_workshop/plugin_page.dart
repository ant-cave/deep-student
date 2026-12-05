// plugin_page.dart — 插件工坊页（展示层：已装插件列表/启停/状态/配置查看）
// 上游出处: src/features/plugin-workshop/（工坊生命周期）+ F1-kernel plugin_*
// 降级说明：工坊的提案→生成→验证→安装生命周期依赖 host 端 JS 扩展热加载，
// Flutter 移动端不可行；本页对齐 F1-kernel 的已装插件管理协议（plugin_list/
// plugin_set_enabled/plugin_get_status/plugin_get_config），展示层为主。
import 'package:flutter/material.dart';

import '../../protocol.dart';
import 'plugin_model.dart';

class PluginWorkshopPage extends StatefulWidget {
  final DsProtocolClient? client;
  const PluginWorkshopPage({super.key, this.client});

  @override
  State<PluginWorkshopPage> createState() => _PluginWorkshopPageState();
}

class _PluginWorkshopPageState extends State<PluginWorkshopPage> {
  bool _loading = false;
  String? _error;
  List<PluginInfo> _plugins = [];
  String? _expandedId;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final c = widget.client;
    if (c == null) {
      setState(() => _error = '未连接 Host');
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    final res = await c.invoke('plugin_list', {});
    if (!mounted) return;
    setState(() {
      _loading = false;
      if (res.ok) {
        _plugins = sortPlugins(parsePluginList(res.decoded));
        _error = null;
      } else {
        _error = res.error ?? '加载失败';
        _plugins = [];
      }
    });
  }

  Future<void> _toggleEnabled(PluginInfo p) async {
    final c = widget.client;
    if (c == null) return;
    final res = await c.invoke('plugin_set_enabled',
        {'id': p.id, 'enabled': !p.enabled});
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(res.ok
            ? '已${!p.enabled ? '启用' : '停用'}：${p.label}'
            : '操作失败：${res.error}')));
    if (res.ok) _load();
  }

  Future<void> _showStatus(PluginInfo p) async {
    final c = widget.client;
    if (c == null) return;
    final statusRes = await c.invoke('plugin_get_status', {'id': p.id});
    final cfgRes = await c.invoke('plugin_get_config', {'id': p.id});
    if (!mounted) return;
    final snap = parsePluginStatus(statusRes.decoded);
    await showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(16),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('${p.label} — 状态', style: Theme.of(ctx).textTheme.titleMedium),
          const SizedBox(height: 8),
          if (snap != null) ...[
            Text('state: ${snap.state}'),
            Text('enabled: ${snap.enabled} · configured: ${snap.configured} · bound: ${snap.bound}'),
            if (snap.loginStatus != null) Text('login: ${snap.loginStatus}'),
            if (snap.accountId != null) Text('account: ${snap.accountId}'),
            if (snap.lastError != null)
              Text('lastError: ${snap.lastError}',
                  style: const TextStyle(color: Colors.red)),
          ] else
            Text('状态查询失败: ${statusRes.error ?? '未知'}'),
          const Divider(height: 24),
          Text('配置（只读，脱敏展示）', style: Theme.of(ctx).textTheme.titleSmall),
          const SizedBox(height: 4),
          Flexible(
            child: SingleChildScrollView(
              child: SelectableText(
                cfgRes.ok ? summarizeConfig(cfgRes.decoded) : '配置查询失败: ${cfgRes.error}',
                style: const TextStyle(fontSize: 11, fontFamily: 'monospace'),
              ),
            ),
          ),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('插件工坊'),
        actions: [
          IconButton(onPressed: _load, icon: const Icon(Icons.refresh)),
        ],
      ),
      body: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: Text(
            '工坊热加载提案/生成/验证为桌面级能力（host JS 扩展），移动端提供已装插件管理。',
            style: Theme.of(context).textTheme.bodySmall!.copyWith(color: Colors.grey),
          ),
        ),
        if (_error != null)
          Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Text('⚠ $_error', style: const TextStyle(color: Colors.red))),
        Expanded(
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : _plugins.isEmpty
                  ? const Center(child: Text('暂无已装插件'))
                  : RefreshIndicator(
                      onRefresh: _load,
                      child: ListView.builder(
                        itemCount: _plugins.length,
                        itemBuilder: (_, i) {
                          final p = _plugins[i];
                          return Card(
                            margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                            child: ListTile(
                              leading: CircleAvatar(
                                radius: 6,
                                backgroundColor: Color(stateColorOf(p.state)),
                              ),
                              title: Text(p.label),
                              subtitle: Text(
                                  '${p.kind} · ${p.state}${p.error != null ? ' · ⚠ ${p.error}' : ''}',
                                  overflow: TextOverflow.ellipsis),
                              trailing: Switch(
                                value: p.enabled,
                                onChanged: (_) => _toggleEnabled(p),
                              ),
                              onTap: () => _showStatus(p),
                            ),
                          );
                        },
                      ),
                    ),
        ),
      ]),
    );
  }

}
