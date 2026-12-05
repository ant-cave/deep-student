/// B5-skills: 技能管理模型（上游 chat/skills loader + skillEnableStorage 对齐）。
///
/// 后端命令（F1/L07 契约）：
/// - `plugin:manager|declarative-skills` → DeclarativeSkillAsset[]（插件声明技能）
/// - `skill_list_directories {path}` → SkillDirectoryEntry[]
/// - `skill_read_file {path}` → SkillFileContent（SKILL.md 解析）
///
/// 启用/禁用对齐上游 skillEnableStorage：**客户端本地覆盖**（停用是技能的
/// 一等状态，不删文件），持久化用 shared_preferences 镜像到主库 settings
/// 的语义（本端存本地，跨会话恢复）。
library;

import 'dart:convert';

class SkillEntry {
  final String id; // 目录名（上游用目录名作 skillId）
  final String path;
  final String name; // SKILL.md frontmatter name，缺省=目录名
  final String? description;
  final String source; // 'global' | 'declarative'
  final bool loaded; // SKILL.md 解析成功

  SkillEntry({
    required this.id,
    required this.path,
    required this.name,
    this.description,
    required this.source,
    required this.loaded,
  });

  factory SkillEntry.fromMarkdown(String dirName, String dirPath, String md,
      {required String source}) {
    final meta = parseSkillFrontmatter(md);
    return SkillEntry(
      id: dirName,
      path: dirPath,
      name: meta['name'] ?? dirName,
      description: meta['description'],
      source: source,
      loaded: meta['name'] != null,
    );
  }

  factory SkillEntry.declarative(Map json) {
    String? s(Object? v) => v is String && v.isNotEmpty ? v : null;
    return SkillEntry(
      id: s(json['id']) ?? s(json['name']) ?? '',
      path: s(json['path']) ?? '',
      name: s(json['name']) ?? s(json['id']) ?? '',
      description: s(json['description']),
      source: 'declarative',
      loaded: true,
    );
  }
}

/// 极简 frontmatter 解析：--- 之间的 `key: value` 行（上游 parseSkillFile
/// 的 YAML 子集；够了：只需要 name/description）。
Map<String, String> parseSkillFrontmatter(String md) {
  final lines = md.split('\n');
  if (lines.isEmpty || lines.first.trim() != '---') return const {};
  final out = <String, String>{};
  for (var i = 1; i < lines.length && lines[i].trim() != '---'; i++) {
    final line = lines[i];
    final idx = line.indexOf(':');
    if (idx <= 0) continue;
    final key = line.substring(0, idx).trim();
    var value = line.substring(idx + 1).trim();
    if (value.startsWith('"') && value.endsWith('"') && value.length >= 2) {
      value = value.substring(1, value.length - 1);
    }
    if (key.isNotEmpty && value.isNotEmpty) out[key] = value;
  }
  return out;
}

/// 启用覆盖表序列化（对齐上游 enableOverrideMap：skillId -> disabled）。
String encodeEnableOverrides(Map<String, bool> map) => jsonEncode(map);

Map<String, bool> decodeEnableOverrides(String? raw) {
  if (raw == null || raw.isEmpty) return {};
  try {
    final parsed = jsonDecode(raw);
    if (parsed is Map) {
      return parsed.map((k, v) => MapEntry(k.toString(), v == true));
    }
  } catch (_) {}
  return {};
}

/// 从上游 plugin:manager|declarative-skills 返回解出技能列表（宽松）。
List<SkillEntry> decodeDeclarativeSkills(Object? decoded) {
  final List raw;
  if (decoded is List) {
    raw = decoded;
  } else if (decoded is Map && decoded['assets'] is List) {
    raw = decoded['assets'] as List;
  } else {
    return const [];
  }
  return raw.whereType<Map>().map(SkillEntry.declarative).where((s) => s.id.isNotEmpty).toList();
}
