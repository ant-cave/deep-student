import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../protocol.dart';
import 'skills_page_model.dart';

/// B5-skills: 技能管理页（上游 skills-management 对齐）。
///
/// - `plugin:manager|declarative-skills` 拉插件声明技能
/// - `skill_list_directories` + `skill_read_file`（全局目录 ~/.dstu/skills
///   由服务端视角枚举失败则降级为仅声明式技能）
/// - 启用/禁用：客户端本地覆盖（shared_preferences 持久化，对齐上游
///   skillEnableStorage 的 localStorage 语义），禁用置灰但不删除
class SkillsPage extends StatefulWidget {
  final DsProtocolClient? client;
  const SkillsPage({super.key, this.client});

  @override
  State<SkillsPage> createState() => _SkillsPageState();
}

class _SkillsPageState extends State<SkillsPage> {
  bool _loading = false;
  String? _error;
  List<SkillEntry> _skills = const [];
  Map<String, bool> _disabled = {};
  static const _prefsKey = 'ds.skill-enable-overrides';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _loadDisabled() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() => _disabled = decodeEnableOverrides(prefs.getString(_prefsKey)));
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
    await _loadDisabled();
    final skills = <SkillEntry>[];

    // 1) 声明式插件技能
    final decl =
        await client.invoke('plugin:manager|declarative-skills', {});
    if (decl.ok) skills.addAll(decodeDeclarativeSkills(decl.decoded));

    // 2) 全局技能目录（路径探测失败静默降级：不少 Host 不暴露家目录）
    for (final dir in const ['~/.dstu/skills', '/root/.dstu/skills']) {
      final entries = await client.invoke('skill_list_directories', {'path': dir});
      if (!entries.ok || entries.decoded is! List) continue;
      for (final e in entries.decoded! as List) {
        if (e is! Map) continue;
        final name = e['name'] as String? ?? '';
        final path = e['path'] as String? ?? '';
        if (name.isEmpty || path.isEmpty) continue;
        final md = await client.invoke('skill_read_file', {'path': '$path/SKILL.md'});
        if (md.ok && md.decoded is Map) {
          final content = (md.decoded as Map)['content'];
          skills.add(content is String
              ? SkillEntry.fromMarkdown(name, path, content, source: 'global')
              : SkillEntry(id: name, path: path, name: name, source: 'global', loaded: false));
        } else {
          skills.add(SkillEntry(id: name, path: path, name: name, source: 'global', loaded: false));
        }
      }
      break; // 第一个可达目录即可
    }

    if (!mounted) return;
    setState(() {
      _skills = skills;
      _loading = false;
      if (skills.isEmpty) _error = null;
    });
  }

  Future<void> _toggleDisabled(SkillEntry s) async {
    final prefs = await SharedPreferences.getInstance();
    final next = {..._disabled};
    if (next[s.id] == true) {
      next.remove(s.id);
    } else {
      next[s.id] = true;
    }
    await prefs.setString(_prefsKey, encodeEnableOverrides(next));
    setState(() => _disabled = next);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 8, 0),
          child: Row(
            children: [
              Expanded(
                child: Text('技能 ${_skills.length} 个 · 停用 ${_disabled.length} 个',
                    style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant)),
              ),
              IconButton(onPressed: _load, icon: const Icon(Icons.refresh)),
            ],
          ),
        ),
        Expanded(
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : _error != null
                  ? Center(child: Text(_error!, style: TextStyle(color: scheme.error)))
                  : _skills.isEmpty
                      ? Center(child: Text('暂无技能', style: TextStyle(color: scheme.onSurfaceVariant)))
                      : ListView.builder(
                          itemCount: _skills.length,
                          itemBuilder: (context, i) {
                            final s = _skills[i];
                            final disabled = _disabled[s.id] == true;
                            return ListTile(
                              leading: Icon(
                                s.loaded ? Icons.extension_outlined : Icons.extension_off_outlined,
                                color: disabled ? scheme.onSurfaceVariant : scheme.primary,
                              ),
                              title: Text(
                                s.name,
                                style: TextStyle(
                                  color: disabled ? scheme.onSurfaceVariant : scheme.onSurface,
                                ),
                              ),
                              subtitle: Text(
                                [s.description ?? '', s.source == 'global' ? '全局' : '插件']
                                    .where((w) => w.isNotEmpty)
                                    .join(' · '),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
                              ),
                              trailing: Switch(
                                value: !disabled,
                                onChanged: (_) => _toggleDisabled(s),
                              ),
                            );
                          },
                        ),
        ),
      ],
    );
  }
}
