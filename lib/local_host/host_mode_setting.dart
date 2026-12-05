/// B9：内核位置选择组件（本地/远程/自动）。
///
/// 位置约束：lib/features/ 与 mobile_shell 本批次禁改，本组件由集成代理挂入
/// 设置页（建议放 about 或连接分组）。持久化走 shared_preferences
/// （kHostModePrefKey）。MVP 数据层二选一不双活，切换时提示数据不互通。
library;

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'host_selector.dart';

/// 内核位置设置项（ListTile 形态，可直接放进设置页 children）。
class HostModeSettingTile extends StatefulWidget {
  final HostMode? initial;
  const HostModeSettingTile({super.key, this.initial});

  @override
  State<HostModeSettingTile> createState() => _HostModeSettingTileState();
}

class _HostModeSettingTileState extends State<HostModeSettingTile> {
  HostMode? _mode;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final sp = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _mode = hostModeFromString(sp.getString(kHostModePrefKey));
      _loading = false;
    });
  }

  Future<void> _set(HostMode m) async {
    final old = _mode;
    final sp = await SharedPreferences.getInstance();
    await sp.setString(kHostModePrefKey, hostModeToString(m));
    if (!mounted) return;
    setState(() => _mode = m);
    if (old != null && old != m) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(kModeSwitchWarning), duration: const Duration(seconds: 4)),
      );
    }
  }

  String _label(HostMode m) {
    switch (m) {
      case HostMode.local:
        return '本地（手机内嵌内核，数据存 OPFS）';
      case HostMode.remote:
        return '远程（服务器 Host，数据存服务器库）';
      case HostMode.auto:
        return '自动（本地 120s 未就绪切远程）';
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const ListTile(title: Text('内核位置: …'));
    final mode = _mode ?? HostMode.auto;
    return ListTile(
      title: const Text('内核位置'),
      subtitle: Text(_label(mode)),
      trailing: DropdownButton<HostMode>(
        value: mode,
        items: HostMode.values
            .map((m) => DropdownMenuItem(value: m, child: Text(_short(m))))
            .toList(),
        onChanged: (m) {
          if (m != null) _set(m);
        },
      ),
    );
  }

  String _short(HostMode m) {
    switch (m) {
      case HostMode.local:
        return '本地';
      case HostMode.remote:
        return '远程';
      case HostMode.auto:
        return '自动';
    }
  }
}
