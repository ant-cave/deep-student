import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../protocol.dart';
import 'skills_page_model.dart';

/// B5-skills: 技能管理页 —— 结构对齐上游 SkillsListBase（卡片列表）。
///
/// 上游形态（components/skills-management/SkillsList.tsx）：
/// - 单列卡片（rounded-2xl）：标题行（名称 + 右上操作）→ 描述（2 行截断）→
///   底部分隔线行（位置/徽标左，启停按钮右）
/// - 停用：整卡内容 opacity-60 + 「已停用」徽标；启停是**右下角描边按钮**
///   而非 Switch
/// - 顶部统计行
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
    final disabledCount = _disabled.length;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 8, 0),
          child: Row(
            children: [
              const Text('技能',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
              const SizedBox(width: 8),
              Expanded(
                child: Text('${_skills.length} 个 · 停用 $disabledCount 个',
                    style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant)),
              ),
              IconButton(onPressed: _load, icon: const Icon(Icons.refresh, size: 20)),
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
                      // 上游为 grid（桌面 2-3 列），移动端单列卡片列表
                      : ListView.separated(
                          padding: const EdgeInsets.all(12),
                          itemCount: _skills.length,
                          separatorBuilder: (_, __) => const SizedBox(height: 12),
                          itemBuilder: (context, i) =>
                              _skillCard(context, _skills[i]),
                        ),
        ),
      ],
    );
  }

  /// 卡片结构对齐上游 SkillCard：标题行 → 描述 → 底部分隔线行（徽标 + 启停按钮）。
  Widget _skillCard(BuildContext context, SkillEntry s) {
    final scheme = Theme.of(context).colorScheme;
    final disabled = _disabled[s.id] == true;
    final dim = disabled ? 0.6 : 1.0;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Opacity(
        opacity: dim,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 顶部：标题 + 来源徽标（上游右上操作区）
              Row(
                children: [
                  Expanded(
                    child: Text(s.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500)),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: scheme.outlineVariant),
                    ),
                    child: Text(s.source == 'global' ? '全局' : '插件',
                        style: TextStyle(fontSize: 10, color: scheme.onSurfaceVariant)),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              // 描述：2 行截断（上游 line-clamp-2）
              Text(
                s.description ?? '暂无描述',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 13, color: scheme.onSurfaceVariant, height: 1.4),
              ),
              const SizedBox(height: 10),
              // 底部分隔线行：停用徽标左，启停按钮右（上游 bottom bar）
              Divider(height: 1, color: scheme.outlineVariant.withValues(alpha: 0.5)),
              const SizedBox(height: 8),
              Row(
                children: [
                  if (disabled)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: scheme.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text('已停用',
                          style: TextStyle(fontSize: 10, color: scheme.onSurfaceVariant)),
                    ),
                  const Spacer(),
                  // 启停按钮（上游为描边小按钮，非 Switch）
                  InkWell(
                    borderRadius: BorderRadius.circular(8),
                    onTap: () => _toggleDisabled(s),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                            color: disabled
                                ? scheme.primary.withValues(alpha: 0.35)
                                : scheme.outlineVariant.withValues(alpha: 0.6)),
                        color: disabled
                            ? scheme.primary.withValues(alpha: 0.10)
                            : scheme.surface.withValues(alpha: 0.4),
                      ),
                      child: Text(
                        disabled ? '启用' : '停用',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          color: disabled ? scheme.primary : scheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
