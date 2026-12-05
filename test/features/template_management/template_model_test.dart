// template_model_test.dart — 模板纯函数层单测（对应上游 lib/__tests__/templateLibrary.viewModeAndImportError.test.ts 的纯函数部分）
import 'package:flutter_test/flutter_test.dart';
import 'dart:convert';

import 'package:ds_flutter_client/features/template_management/template_model.dart';

AnkiTemplate t({
  String id = 't1',
  String name = '模板A',
  String noteType = 'basic',
  List<String> fields = const ['正面', '背面'],
  String front = '{{正面}}',
  String back = '{{背面}}',
  bool builtin = false,
  String cssStyle = '',
  String fieldExtractionRules = '',
  String? updated,
  String? created,
}) =>
    AnkiTemplate(
      id: id,
      name: name,
      description: '描述$name',
      version: '1.0.0',
      previewFront: front,
      previewBack: back,
      noteType: noteType,
      fields: fields,
      generationPrompt: '',
      frontTemplate: front,
      backTemplate: back,
      cssStyle: '',
      fieldExtractionRules: '',
      isBuiltIn: builtin,
      updatedAt: updated,
      createdAt: created,
    );

void main() {
  group('templateKindOf（上游 getTemplateKind）', () {
    test('note_type 含 cloze → 填空', () {
      expect(templateKindOf(t(noteType: 'Cloze')), 2);
      expect(templateKindOf(t(noteType: '填空卡')), 2);
    });
    test('模板代码含 cloze 语法 → 填空', () {
      expect(templateKindOf(t(front: '{{cloze:1}}')), 2);
      expect(templateKindOf(t(back: '{{c1::答案}}')), 2);
    });
    test('basic/空 → 问答', () {
      expect(templateKindOf(t(noteType: 'basic')), 1);
      expect(templateKindOf(t(noteType: '')), 1);
      expect(templateKindOf(t(noteType: '问答')), 1);
    });
    test('其他 → 0', () {
      expect(templateKindOf(t(noteType: 'special')), 0);
    });
  });

  group('filterAndSortTemplates（上游 filterAndSortTemplates）', () {
    final list = [
      t(id: 'a', name: 'Alpha', noteType: 'basic', fields: ['a'], updated: '2026-01-01T00:00:00Z', builtin: true),
      t(id: 'b', name: 'Beta填空', noteType: 'cloze', fields: ['a', 'b', 'c'], updated: '2026-02-01T00:00:00Z'),
      t(id: 'c', name: 'Gamma', noteType: 'basic', updated: '2025-12-01T00:00:00Z', created: '2025-12-01T00:00:00Z'),
    ];
    test('搜索命中名称/字段', () {
      final r = filterAndSortTemplates(list, const TemplateLibraryQuery(search: 'alpha'));
      expect(r.map((e) => e.id).toList(), ['a']);
    });
    test('类型筛选', () {
      final r = filterAndSortTemplates(list, const TemplateLibraryQuery(typeFilter: 'cloze'));
      expect(r.map((e) => e.id).toList(), ['b']);
    });
    test('来源筛选 builtin/custom', () {
      expect(
          filterAndSortTemplates(list, const TemplateLibraryQuery(sourceFilter: 'builtin'))
              .map((e) => e.id),
          ['a']);
      expect(
          filterAndSortTemplates(list, const TemplateLibraryQuery(sourceFilter: 'custom'))
              .map((e) => e.id)
              .toSet(),
          {'b', 'c'});
    });
    test('排序 updated_desc / fields_desc / name_asc', () {
      expect(
          filterAndSortTemplates(list, const TemplateLibraryQuery()).map((e) => e.id),
          ['b', 'a', 'c']);
      expect(
          filterAndSortTemplates(list, const TemplateLibraryQuery(sortOrder: 'fields_desc'))
              .map((e) => e.id),
          ['b', 'c', 'a']);
      expect(
          filterAndSortTemplates(list, const TemplateLibraryQuery(sortOrder: 'name_asc'))
              .first
              .name,
          'Alpha');
    });
    test('hasActiveFilters', () {
      expect(const TemplateLibraryQuery().hasActiveFilters, false);
      expect(const TemplateLibraryQuery(search: 'x').hasActiveFilters, true);
    });
  });

  group('解析', () {
    test('parseTemplateList 容错解析 CustomAnkiTemplate', () {
      final r = parseTemplateList([
        {'id': 'x', 'name': 'X', 'description': '', 'version': '1', 'note_type': 'basic', 'fields': ['a'], 'is_built_in': true},
      ]);
      expect(r.single.isBuiltIn, true);
      expect(r.single.fields, ['a']);
    });
    test('duplicateOf 复制副本非内置、改名（上游「复制副本」语义）', () {
      final c = duplicateOf(t(builtin: true), 'new', '副本名');
      expect(c.isBuiltIn, false);
      expect(c.name, '副本名');
      expect(c.frontTemplate, t().frontTemplate);
    });
  });

  group('导入导出', () {
    test('buildImportPayload 对齐 TemplateImportRequest', () {
      final p = jsonDecode(buildImportPayload('{"id":"x"}', true)) as Map;
      expect(p['template_data'], '{"id":"x"}');
      expect(p['overwrite_existing'], true);
    });
    test('formatImportError 可读化', () {
      expect(formatImportError('duplicate key error'), contains('重复'));
      expect(formatImportError('bad JSON'), contains('JSON'));
    });
  });
}
