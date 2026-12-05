// SPEC.md — 模板管理模块（B8-batch3 模块1）
# 模板管理（template-management）

## 上游出处
- 上游模块：`/root/deep-student/src/features/template-management/`
  - `TemplateManagementApp.tsx`（1474行，主应用）
  - `components/TemplateBrowser.tsx`（709行，浏览器列表/操作）
  - `components/TemplateToolbar.tsx` / `components/TemplateInlinePanels.tsx`
  - `lib/templateLibrary.ts`（183行，纯函数层：类型识别/搜索/筛选/排序/导入错误可读化）
- 协议：`contracts/ipc/L16-anki.json`
  - `get_all_custom_templates` → CustomAnkiTemplate[]
  - `get_custom_template_by_id(templateId)` → CustomAnkiTemplate | null
  - `create_custom_template(request: CreateTemplateRequest)` → string(id)
  - `update_custom_template(templateId, request: UpdateTemplateRequest)` → null
  - `delete_custom_template(templateId)` → serde_json::Value
  - `get_default_template_id` / `set_default_template(templateId)`
  - `import_builtin_templates()` / `export_template(templateId)` / `import_template(TemplateImportRequest)`
  - `$defs`：CustomAnkiTemplate / CreateTemplateRequest（required 含 css_style、field_extraction_rules）/ UpdateTemplateRequest / TemplateImportRequest

## 实现范围（移动端子集）
- 模板列表 + 搜索（名称/描述/字段）+ 类型筛选（basic/cloze/other）+ 来源筛选（内置/自定义）+ 排序（更新/创建/名称/字段数）
- 详情面板：字段、正反面模板文本预览
- 操作：设为默认、复制副本（is_built_in=false 语义）、导出（复制 JSON 到剪贴板）、编辑、删除（内置模板"升级会复活"提示）
- 新建/编辑表单（CreateTemplateRequest / UpdateTemplateRequest 全量字段）
- 导入内置模板（import_builtin_templates）

## 缩水标注
- 上游 iframe 等比缩放 CSS 渲染预览（ScaledTemplatePreview，设计宽 500px）→ 移动端用纯文本预览，不做 iframe/HTML 渲染
- 键盘导航（方向键/Enter/Delete）省略
- localStorage 视图模式持久化省略（移动端单视图）
- 批量导入 `import_custom_templates_bulk` 未做 UI（协议支持，后续可加）

## 已知运行时约束（e2e 实测发现）
- CreateTemplateRequest 必填 `css_style`（string）与 `field_extraction_rules`（map[fieldName]→{field_type,is_required,description}），生成提示词（generation_prompt）不能为空，每个字段必须有提取规则（host/plugins/chatanki/equivalence/templates.json 实测样例）
