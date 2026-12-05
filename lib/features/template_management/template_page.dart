// template_page.dart — 模板管理页（题库/笔记模板的列表/套用/自定义）
// 上游出处: src/features/template-management/{TemplateManagementApp.tsx,
// components/TemplateBrowser.tsx, components/TemplateToolbar.tsx,
// components/TemplateInlinePanels.tsx}
// 移动端子集：列表/搜索/筛选/排序 + 查看/复制副本/删除 + 导入内置模板 +
// 新建/编辑（表单）+ 默认模板设置 + 导出(JSON 文本)。iframe 缩放预览缩水为
// 纯文本预览；模板 CSS 渲染预览标注为桌面级功能。
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'dart:convert';

import '../../protocol.dart';
import 'template_model.dart';

class TemplatePage extends StatefulWidget {
  final DsProtocolClient? client;
  const TemplatePage({super.key, this.client});

  @override
  State<TemplatePage> createState() => _TemplatePageState();
}

class _TemplatePageState extends State<TemplatePage> {
  bool _loading = false;
  String? _error;
  List<AnkiTemplate> _templates = [];
  String? _defaultTemplateId;
  TemplateLibraryQuery _query = const TemplateLibraryQuery();
  AnkiTemplate? _detail;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<InvokeResult?> _try(String cmd, Object? args) async {
    final c = widget.client;
    if (c == null) return null;
    return c.invoke(cmd, args);
  }

  Future<void> _load() async {
    if (widget.client == null) {
      setState(() => _error = '未连接 Host');
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    final res = await _try('get_all_custom_templates', {});
    final defRes = await _try('get_default_template_id', {});
    if (!mounted) return;
    setState(() {
      _loading = false;
      if (res == null || !res.ok) {
        _error = res?.error ?? '未连接 Host';
        _templates = [];
      } else {
        _templates = parseTemplateList(res.decoded);
        _error = null;
      }
      _defaultTemplateId =
          defRes != null && defRes.ok && defRes.decoded is String
              ? defRes.decoded as String
              : null;
    });
  }

  Future<void> _setDefault(AnkiTemplate t) async {
    final res = await _try('set_default_template', {'templateId': t.id});
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(res != null && res.ok
            ? '已设为默认模板：${t.name}'
            : '设置失败：${res?.error}')));
    if (res != null && res.ok) setState(() => _defaultTemplateId = t.id);
  }

  Future<void> _deleteTemplate(AnkiTemplate t) async {
    final res = await _try('delete_custom_template', {'templateId': t.id});
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(res != null && res.ok
            ? '已删除（内置模板重新导入内置库会复活）'
            : '删除失败：${res?.error}')));
    if (res != null && res.ok) {
      setState(() => _detail = null);
      _load();
    }
  }

  Future<void> _importBuiltin() async {
    final res = await _try('import_builtin_templates', {});
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(res != null && res.ok
            ? '内置模板导入完成'
            : '导入失败：${res?.error}')));
    if (res != null && res.ok) _load();
  }

  Future<void> _exportTemplate(AnkiTemplate t) async {
    final res = await _try('export_template', {'templateId': t.id});
    if (!mounted) return;
    if (res == null || !res.ok) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('导出失败：${res?.error}')));
      return;
    }
    final export = parseTemplateExport(res.decoded);
    final data = export?['template_data'] as String? ?? jsonEncode(t.toJson());
    await Clipboard.setData(ClipboardData(text: data));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('导出 JSON 已复制到剪贴板')));
  }

  Future<void> _duplicate(AnkiTemplate t) async {
    final copy = duplicateOf(t, '', '${t.name}（副本）');
    final res = await _try('create_custom_template', {'request': copy.toCreateRequest()});
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(res != null && res.ok
            ? '副本已创建'
            : '创建副本失败：${formatImportError(res?.error ?? '')}')));
    if (res != null && res.ok) _load();
  }

  Future<void> _openEditor([AnkiTemplate? existing]) async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _TemplateEditorSheet(
        client: widget.client,
        existing: existing,
      ),
    );
    if (saved == true) _load();
  }

  @override
  Widget build(BuildContext context) {
    final visible = filterAndSortTemplates(_templates, _query);
    return Scaffold(
      appBar: AppBar(
        title: const Text('模板管理'),
        actions: [
          IconButton(onPressed: _importBuiltin, icon: const Icon(Icons.download), tooltip: '导入内置模板'),
          IconButton(onPressed: () => _openEditor(), icon: const Icon(Icons.add), tooltip: '新建模板'),
          IconButton(onPressed: _load, icon: const Icon(Icons.refresh)),
        ],
      ),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          child: Row(children: [
            Expanded(
              child: TextField(
                decoration: const InputDecoration(
                    hintText: '搜索名称/描述/字段…', isDense: true, prefixIcon: Icon(Icons.search)),
                onChanged: (v) => setState(() => _query = TemplateLibraryQuery(
                    search: v,
                    typeFilter: _query.typeFilter,
                    sourceFilter: _query.sourceFilter,
                    sortOrder: _query.sortOrder)),
              ),
            ),
            const SizedBox(width: 8),
            DropdownButton<String>(
              value: _query.typeFilter,
              items: const [
                DropdownMenuItem(value: 'all', child: Text('全部类型')),
                DropdownMenuItem(value: 'basic', child: Text('问答')),
                DropdownMenuItem(value: 'cloze', child: Text('填空')),
                DropdownMenuItem(value: 'other', child: Text('其他')),
              ],
              onChanged: (v) => setState(() => _query = TemplateLibraryQuery(
                  search: _query.search,
                  typeFilter: v ?? 'all',
                  sourceFilter: _query.sourceFilter,
                  sortOrder: _query.sortOrder)),
            ),
            const SizedBox(width: 8),
            DropdownButton<String>(
              value: _query.sourceFilter,
              items: const [
                DropdownMenuItem(value: 'all', child: Text('全部来源')),
                DropdownMenuItem(value: 'builtin', child: Text('内置')),
                DropdownMenuItem(value: 'custom', child: Text('自定义')),
              ],
              onChanged: (v) => setState(() => _query = TemplateLibraryQuery(
                  search: _query.search,
                  typeFilter: _query.typeFilter,
                  sourceFilter: v ?? 'all',
                  sortOrder: _query.sortOrder)),
            ),
            DropdownButton<String>(
              value: _query.sortOrder,
              items: const [
                DropdownMenuItem(value: 'updated_desc', child: Text('最近更新')),
                DropdownMenuItem(value: 'created_desc', child: Text('最近创建')),
                DropdownMenuItem(value: 'name_asc', child: Text('名称')),
                DropdownMenuItem(value: 'fields_desc', child: Text('字段数')),
              ],
              onChanged: (v) => setState(() => _query = TemplateLibraryQuery(
                  search: _query.search,
                  typeFilter: _query.typeFilter,
                  sourceFilter: _query.sourceFilter,
                  sortOrder: v ?? 'updated_desc')),
            ),
          ]),
        ),
        if (_error != null)
          Padding(
              padding: const EdgeInsets.all(12),
              child: Text('⚠ $_error', style: const TextStyle(color: Colors.red))),
        Expanded(
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : visible.isEmpty
                  ? Center(child: Text(_query.hasActiveFilters ? '无匹配模板' : '暂无模板，右上角可导入内置模板'))
                  : ListView.builder(
                      itemCount: visible.length,
                      itemBuilder: (_, i) {
                        final t = visible[i];
                        final kind = templateKindOf(t) == 2
                            ? '填空'
                            : templateKindOf(t) == 1
                                ? '问答'
                                : '其他';
                        final isDefault = t.id == _defaultTemplateId;
                        return Card(
                          margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                          child: ListTile(
                            title: Row(children: [
                              Expanded(child: Text(t.name, overflow: TextOverflow.ellipsis)),
                              if (isDefault)
                                const Padding(
                                    padding: EdgeInsets.only(left: 4),
                                    child: Icon(Icons.star, size: 16, color: Colors.amber)),
                            ]),
                            subtitle: Text(
                              '$kind · ${t.isBuiltIn ? '内置' : '自定义'} · ${t.fields.length} 字段'
                              '${t.updatedAt != null ? ' · ${t.updatedAt!.substring(0, 10.clamp(0, t.updatedAt!.length))}' : ''}',
                              overflow: TextOverflow.ellipsis,
                            ),
                            onTap: () => setState(() => _detail = _detail?.id == t.id ? null : t),
                          ),
                        );
                      },
                    ),
        ),
        if (_detail != null) _buildDetailPanel(_detail!),
      ]),
    );
  }

  Widget _buildDetailPanel(AnkiTemplate t) {
    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        border: Border(top: BorderSide(color: Theme.of(context).dividerColor)),
      ),
      padding: const EdgeInsets.all(12),
      child: DefaultTextStyle(
        style: Theme.of(context).textTheme.bodySmall!,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          Row(children: [
            Expanded(child: Text(t.name, style: Theme.of(context).textTheme.titleMedium)),
            IconButton(onPressed: () => setState(() => _detail = null), icon: const Icon(Icons.close)),
          ]),
          if (t.description.isNotEmpty) Text(t.description),
          const SizedBox(height: 4),
          Text('字段: ${t.fields.join(' / ')}'),
          const SizedBox(height: 4),
          Flexible(child: SingleChildScrollView(
            child: Text('正面模板:\n${t.frontTemplate}\n\n背面模板:\n${t.backTemplate}',
                maxLines: 6, overflow: TextOverflow.ellipsis),
          )),
          const SizedBox(height: 8),
          Wrap(spacing: 8, children: [
            FilledButton.tonal(onPressed: () => _setDefault(t), child: const Text('设为默认')),
            FilledButton.tonal(onPressed: () => _duplicate(t), child: const Text('复制副本')),
            FilledButton.tonal(onPressed: () => _exportTemplate(t), child: const Text('导出')),
            FilledButton.tonal(onPressed: () => _openEditor(t), child: const Text('编辑')),
            FilledButton.tonal(
                style: FilledButton.styleFrom(foregroundColor: Colors.red),
                onPressed: () => _deleteTemplate(t),
                child: const Text('删除')),
          ]),
        ]),
      ),
    );
  }
}

/// 新建/编辑模板表单（CreateTemplateRequest / UpdateTemplateRequest 全量字段）
class _TemplateEditorSheet extends StatefulWidget {
  final DsProtocolClient? client;
  final AnkiTemplate? existing;
  const _TemplateEditorSheet({this.client, this.existing});

  @override
  State<_TemplateEditorSheet> createState() => _TemplateEditorSheetState();
}

class _TemplateEditorSheetState extends State<_TemplateEditorSheet> {
  late final TextEditingController _name =
      TextEditingController(text: widget.existing?.name ?? '');
  late final TextEditingController _desc =
      TextEditingController(text: widget.existing?.description ?? '');
  late final TextEditingController _noteType =
      TextEditingController(text: widget.existing?.noteType ?? 'basic');
  late final TextEditingController _fields = TextEditingController(
      text: widget.existing?.fields.join(', ') ?? '正面, 背面');
  late final TextEditingController _front =
      TextEditingController(text: widget.existing?.frontTemplate ?? '{{正面}}');
  late final TextEditingController _back =
      TextEditingController(text: widget.existing?.backTemplate ?? '{{背面}}');
  late final TextEditingController _genPrompt =
      TextEditingController(text: widget.existing?.generationPrompt ?? '');
  bool _saving = false;

  Future<void> _save() async {
    if (widget.client == null) return;
    setState(() => _saving = true);
    final fields = _fields.text
        .split(RegExp('[,，]'))
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();
    if (widget.existing == null) {
      final req = AnkiTemplate(
        id: '',
        name: _name.text.trim(),
        description: _desc.text.trim(),
        version: '1.0.0',
        previewFront: _front.text,
        previewBack: _back.text,
        noteType: _noteType.text.trim(),
        fields: fields,
        generationPrompt: _genPrompt.text,
        frontTemplate: _front.text,
        backTemplate: _back.text,
        cssStyle: '',
        fieldExtractionRules: '',
        isBuiltIn: false,
      ).toCreateRequest();
      final res = await widget.client!.invoke('create_custom_template', {'request': req});
      setState(() => _saving = false);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(res.ok ? '模板已创建' : '创建失败：${formatImportError(res.error ?? '')}')));
      if (res.ok) Navigator.of(context).pop(true);
    } else {
      final req = {
        'name': _name.text.trim(),
        'description': _desc.text.trim(),
        'note_type': _noteType.text.trim(),
        'fields': fields,
        'front_template': _front.text,
        'back_template': _back.text,
        'generation_prompt': _genPrompt.text,
        'expected_version': widget.existing!.version,
      };
      final res = await widget.client!
          .invoke('update_custom_template', {'templateId': widget.existing!.id, 'request': req});
      setState(() => _saving = false);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(res.ok ? '模板已更新' : '更新失败：${formatImportError(res.error ?? '')}')));
      if (res.ok) Navigator.of(context).pop(true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
          left: 16, right: 16, top: 16,
          bottom: MediaQuery.of(context).viewInsets.bottom + 16),
      child: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(widget.existing == null ? '新建模板' : '编辑模板',
              style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 12),
          TextField(controller: _name, decoration: const InputDecoration(labelText: '名称')),
          TextField(controller: _desc, decoration: const InputDecoration(labelText: '描述')),
          TextField(controller: _noteType, decoration: const InputDecoration(labelText: 'note_type（basic/cloze…）')),
          TextField(controller: _fields, decoration: const InputDecoration(labelText: '字段（逗号分隔）')),
          TextField(controller: _front, decoration: const InputDecoration(labelText: '正面模板'), maxLines: 3),
          TextField(controller: _back, decoration: const InputDecoration(labelText: '背面模板'), maxLines: 3),
          TextField(controller: _genPrompt, decoration: const InputDecoration(labelText: '生成 Prompt（可选）'), maxLines: 2),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: _saving || _name.text.trim().isEmpty ? null : _save,
            child: Text(_saving ? '保存中…' : '保存'),
          ),
        ]),
      ),
    );
  }
}
