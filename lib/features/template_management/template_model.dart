// template_model.dart — 模板管理数据模型 + 协议解析 + 纯函数层
// 协议出处（上游只读精读）:
// - contracts/ipc/L16-anki.json:
//   get_all_custom_templates() -> CustomAnkiTemplate[]
//   get_custom_template_by_id(templateId) -> CustomAnkiTemplate | null
//   create_custom_template(request: CreateTemplateRequest) -> string(id)
//   update_custom_template(templateId, request: UpdateTemplateRequest) -> null
//   delete_custom_template(templateId) -> serde_json::Value
//   get_default_template_id() -> string
//   set_default_template(templateId) -> null
//   import_builtin_templates() -> string
//   export_template(templateId) -> TemplateExportResponse {template_data}
//   import_template(request: TemplateImportRequest {template_data, overwrite_existing}) -> ?
// - $defs: CustomAnkiTemplate / CreateTemplateRequest / UpdateTemplateRequest
// - 上游纯函数层: src/features/template-management/lib/templateLibrary.ts
//   (getTemplateKind / filterAndSortTemplates / TemplateLibraryQuery)
import 'dart:convert';

/// L16 $defs CustomAnkiTemplate（全部字段见 schema，解析做容错）
class AnkiTemplate {
  final String id;
  final String name;
  final String description;
  final String? author;
  final String version;
  final String previewFront;
  final String previewBack;
  final String noteType;
  final List<String> fields;
  final String generationPrompt;
  final String frontTemplate;
  final String backTemplate;
  final String cssStyle;
  final String fieldExtractionRules;
  final bool isBuiltIn;
  final String? createdAt;
  final String? updatedAt;

  const AnkiTemplate({
    required this.id,
    required this.name,
    required this.description,
    this.author,
    required this.version,
    required this.previewFront,
    required this.previewBack,
    required this.noteType,
    required this.fields,
    required this.generationPrompt,
    required this.frontTemplate,
    required this.backTemplate,
    required this.cssStyle,
    required this.fieldExtractionRules,
    required this.isBuiltIn,
    this.createdAt,
    this.updatedAt,
  });

  factory AnkiTemplate.fromJson(Object? j) {
    final m = (j as Map?)?.cast<String, Object?>() ?? const {};
    return AnkiTemplate(
      id: (m['id'] ?? '') as String,
      name: (m['name'] ?? '') as String,
      description: (m['description'] ?? '') as String,
      author: m['author'] as String?,
      version: (m['version'] ?? '') as String,
      previewFront: (m['preview_front'] ?? '') as String,
      previewBack: (m['preview_back'] ?? '') as String,
      noteType: (m['note_type'] ?? '') as String,
      fields: ((m['fields'] as List?) ?? const [])
          .map((e) => e is String ? e : '$e')
          .toList(),
      generationPrompt: (m['generation_prompt'] ?? '') as String,
      frontTemplate: (m['front_template'] ?? '') as String,
      backTemplate: (m['back_template'] ?? '') as String,
      cssStyle: (m['css_style'] ?? '') as String,
      fieldExtractionRules: (m['field_extraction_rules'] ?? '') as String,
      isBuiltIn: m['is_built_in'] == true,
      createdAt: m['created_at'] as String?,
      updatedAt: m['updated_at'] as String?,
    );
  }

  Map<String, Object?> toJson() => {
        'id': id, 'name': name, 'description': description,
        if (author != null) 'author': author,
        'version': version, 'preview_front': previewFront,
        'preview_back': previewBack, 'note_type': noteType,
        'fields': fields, 'generation_prompt': generationPrompt,
        'front_template': frontTemplate, 'back_template': backTemplate,
        'css_style': cssStyle, 'field_extraction_rules': fieldExtractionRules,
        'is_built_in': isBuiltIn,
        if (createdAt != null) 'created_at': createdAt,
        if (updatedAt != null) 'updated_at': updatedAt,
      };

  /// CreateTemplateRequest 全量请求体（L16 $defs）
  Map<String, Object?> toCreateRequest() => {
        'name': name, 'description': description,
        'author': author, 'version': version,
        'preview_front': previewFront, 'preview_back': previewBack,
        'note_type': noteType, 'fields': fields,
        'generation_prompt': generationPrompt,
        'front_template': frontTemplate, 'back_template': backTemplate,
      };
}

/// 复制副本：上游 TemplateBrowser「复制副本」= 全字段保留、新名称、非内置
AnkiTemplate duplicateOf(AnkiTemplate t, String newId, String newName) =>
    AnkiTemplate(
      id: newId,
      name: newName,
      description: t.description,
      author: t.author,
      version: t.version,
      previewFront: t.previewFront,
      previewBack: t.previewBack,
      noteType: t.noteType,
      fields: List.of(t.fields),
      generationPrompt: t.generationPrompt,
      frontTemplate: t.frontTemplate,
      backTemplate: t.backTemplate,
      cssStyle: t.cssStyle,
      fieldExtractionRules: t.fieldExtractionRules,
      isBuiltIn: false,
    );

/// ── 类型识别（templateLibrary.ts getTemplateKind 移植）──
const _clozeMarkerPattern =
    r'\{\{\s*cloze:.*|__CLOZE__|\{\{\s*c\d+::.*';

/// 1=basic / 2=cloze / 0=other —— 上游优先看 note_type，其次看 cloze 语法
int templateKindOf(AnkiTemplate t) {
  final nt = t.noteType.toLowerCase();
  if (nt.contains('cloze') || t.noteType.contains('填空')) return 2;
  final code = '${t.frontTemplate}\n${t.backTemplate}';
  if (RegExp(_clozeMarkerPattern, caseSensitive: false).hasMatch(code)) {
    return 2;
  }
  if (nt.isEmpty || nt.contains('basic') || t.noteType.contains('问答')) {
    return 1;
  }
  return 0;
}

/// ── 检索/筛选/排序（filterAndSortTemplates 移植）──
class TemplateLibraryQuery {
  final String search;
  final String typeFilter; // all|basic|cloze|other
  final String sourceFilter; // all|builtin|custom
  final String sortOrder; // updated_desc|created_desc|name_asc|fields_desc
  const TemplateLibraryQuery({
    this.search = '',
    this.typeFilter = 'all',
    this.sourceFilter = 'all',
    this.sortOrder = 'updated_desc',
  });

  bool get hasActiveFilters =>
      search.trim().isNotEmpty ||
      typeFilter != 'all' ||
      sourceFilter != 'all';
}

int _safeTime(String? v) {
  if (v == null || v.isEmpty) return 0;
  try {
    return DateTime.parse(v).millisecondsSinceEpoch;
  } catch (_) {
    return 0;
  }
}

bool _matchesSearch(AnkiTemplate t, String needle) {
  if (needle.isEmpty) return true;
  final haystacks = [
    t.name, t.description, t.author ?? '', t.noteType, ...t.fields,
  ];
  return haystacks.any((v) => v.toLowerCase().contains(needle));
}

List<AnkiTemplate> filterAndSortTemplates(
    List<AnkiTemplate> templates, TemplateLibraryQuery q) {
  final needle = q.search.trim().toLowerCase();
  final filtered = templates.where((t) {
    if (!_matchesSearch(t, needle)) return false;
    if (q.typeFilter != 'all') {
      final kind = templateKindOf(t);
      final want = q.typeFilter == 'basic'
          ? 1
          : q.typeFilter == 'cloze'
              ? 2
              : 0;
      if (kind != want) return false;
    }
    if (q.sourceFilter == 'builtin' && !t.isBuiltIn) return false;
    if (q.sourceFilter == 'custom' && t.isBuiltIn) return false;
    return true;
  }).toList();

  switch (q.sortOrder) {
    case 'name_asc':
      filtered.sort((a, b) =>
          a.name.toLowerCase().compareTo(b.name.toLowerCase()));
      break;
    case 'created_desc':
      filtered.sort((a, b) =>
          _safeTime(b.createdAt).compareTo(_safeTime(a.createdAt)));
      break;
    case 'fields_desc':
      filtered.sort((a, b) => b.fields.length.compareTo(a.fields.length));
      break;
    case 'updated_desc':
    default:
      filtered.sort((a, b) =>
          _safeTime(b.updatedAt).compareTo(_safeTime(a.updatedAt)));
  }
  return filtered;
}

/// ── 导入失败可读化（templateLibrary.ts 尾部思路的 Dart 简版）──
String formatImportError(Object err) {
  final s = err.toString();
  if (s.contains('duplicate') || s.contains('already exists')) {
    return '模板 ID 重复：导入前请启用“覆盖已有”或改名';
  }
  if (s.contains('JSON') || s.contains('json')) return '模板 JSON 解析失败，请检查导出文件格式';
  return s.length > 160 ? s.substring(0, 160) : s;
}

List<AnkiTemplate> parseTemplateList(Object? decoded) => (decoded as List? ?? const [])
    .map((e) => AnkiTemplate.fromJson(e))
    .toList();

String? parseCreatedTemplateId(Object? decoded) =>
    decoded is String ? decoded : null;

Map<String, Object?>? parseTemplateExport(Object? decoded) =>
    decoded is Map ? decoded.cast<String, Object?>() : null;

/// 导出 payload：TemplateImportRequest {template_data, overwrite_existing}
String buildImportPayload(String templateData, bool overwriteExisting) =>
    jsonEncode({'template_data': templateData, 'overwrite_existing': overwriteExisting});
