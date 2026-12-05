# B6 批次1：笔记模块规格（Flutter 侧实现依据）

来源：上游仓库 `/root/deep-student` 只读精读。所有上游出处以 `src/features/notes/...`
与 `contracts/ipc/L10-notes.json` 为准。

## 1. 协议命令（contracts/ipc/L10-notes.json，共 81 个命令）

本批次实现所用命令（schema 已逐条核对）：

| 命令 | args | result | 上游出处 |
|---|---|---|---|
| `notes_list` / `notes_list_meta` | `{subject?, limit?, offset?}` | `NoteItem[]` | notes.rs:1110/1128 |
| `notes_get` | `{subject?, id}` | `NoteItem` | notes.rs:1327 |
| `notes_create` | `{subject?, note: NewNotePayload{title, content_md, tags?}}` | `NoteItem` | notes.rs:1206 |
| `notes_update` | `{subject?, note: UpdateNotePayload{id, title?, content_md?, tags?, ...}, lease?}` | `NoteItem` | notes.rs:1245 |
| `notes_delete` | `{subject?, id}` | `bool` | notes.rs:1342 |
| `notes_search` | `{subject?, keyword, limit?}` | `NotesSearchHit[]{id,title,snippet}` | notes.rs:3129 |
| `notes_list_tags` | `{subject?}` | `string[]` | notes.rs:3040 |
| `notes_set_favorite` | `{subject?, id, favorite}` | — | notes.rs |
| `notes_get_pref` / `notes_set_pref` | `{key}` / `{key, value}` | `string?` / `bool` | notes.rs:2326/2313 |
| `notes_get_backlinks` / `notes_get_outgoing_links` | `{subject?, noteId}` | backlink/link 数组 | notes.rs:3384/3403 |
| 联动：`chat_v2_create_session` + `chat_v2_send_message` | 见 PROTOCOL_NOTES.md §8 | — | L04-chat-session |

数据结构（L10-notes.json $defs）：
- `NoteItem = {id, title, content_md, tags[], created_at, updated_at, is_favorite}`
- `NewNotePayload = {title, content_md, tags?}`
- `UpdateNotePayload = {id, title?, content_md?, tags?, should_reindex?, ...}`（仅 id 必填）
- `NotesSearchHit = {id, title, snippet}`

注意：notes_update 的编辑器租约 `lease`（NoteLeaseAuth）与 `notes_editor_*` 系列命令
属于多窗口协作（上游 noteHostCoordinator.ts）；单客户端移动端 MVP 传 null 即可，
不实现租约心跳（见 §5 缩水清单）。

## 2. 上游功能清单（组件级出处）

### 目录树 / 侧栏
- `notesUtils.ts`：`TreeNode`/`TreeData`（note|folder|reference 三类节点）、
  `sortTreeChildren`（文件夹永远排笔记前，6 种排序 name/modified/created × asc/desc）、
  `getPathToNote`（面包屑，防环 visited + MAX_DEPTH）。
- `stores/notesTreeStore.ts` + `hooks/useFolderStorage.ts`：文件夹树不是后端实体，
  存在 **pref `notes_folders`**（`{folders: {fld_xxx: {title, children[]}}, rootChildren: []}`），
  文件夹 id `fld_<nanoid8>`；笔记可在文件夹间移动、新建/重命名/删除文件夹。

### 编辑器
- `NotesCrepeEditor.tsx`（Milkdown Crepe 富文本）+ `hooks/useNoteSaveEngine.ts`：
  **自动保存防抖 `AUTO_SAVE_DEBOUNCE_MS = 1500`**，字数统计 `countNoteChars`。
- `notesUtils.ts` `computeNoteStats`：charCount（非空白字符）、wordCount =
  CJK 按字 + 拉丁按词、readingMinutes = wordCount/300 向上取整（空为 0）。
- `notesUtils.ts` `normalizeContentForEditor`：旧笔记可能存 ProseMirror JSON，
  递归抽取 `text` 节点回退为纯文本。
- 源码模式：`components/NoteSourceEditor.tsx`（CodeMirror markdown，懒加载）。
- 查找替换 `components/FindReplacePanel.tsx`；浮动目录 `NoteFloatingToc.tsx`；
  模板 `noteTemplates.ts` / `NotesTemplatePanel.tsx`；历史版本 `NoteHistoryPanel.tsx` +
  `notes_history_*` 命令；冲突横幅 `hooks/useNoteConflict.ts`（expected_updated_at 乐观锁）。

### Wiki 链接
- `wikilinks.ts` / `createFromWikilink.ts`：`[[标题]]` 语法；点击不存在的 wikilink
  可**创建同名笔记**（CREATE_FROM_WIKILINK_EVENT）；反链/出链
  `notes_get_backlinks` / `notes_get_outgoing_links`（rebuild 由 `notes_rebuild_links`）。

### 列表 / 搜索 / 标签
- 全文搜索 `notes_search`（FTS，snippet 高亮）；标签聚合 `notes_list_tags`；
  收藏 `notes_set_favorite`；回收站 `notes_list_deleted` / `notes_restore` /
  `notes_hard_delete` / `notes_empty_trash`（上游 `moveNoteToTrash.ts`）。

### 对话/资料联动（上游）
- `generateCardsFromNote.ts`：从笔记生成闪卡（anki_cards 事件链）。
- `noteToMindmap.ts`：笔记→思维导图。
- AI 审阅 `aiReview.ts` / `AIDiffPanel.tsx`（LLM diff 评审）。
- 编辑器内 `openQuickAssistantWindow`（划词问 AI）。
- 学习属性 `noteLearningProps.ts`（关联资源/复习计划）。

## 3. Flutter 本批次实现范围（B6-notes）

- **列表页**：`notes_list_meta` 全量 + pref `notes_folders` 目录树
  （文件夹在前，`sortTreeChildren` 语义：modified_desc）；顶部搜索框走
  `notes_search` 真全文检索；标签横滑条走 `notes_list_tags` 过滤。
- **编辑器页**：标题 + Markdown 正文（TextField 单编辑器），1500ms 防抖
  `notes_update` 自动保存；实时预览复用 `lib/app/markdown_lite.dart`；
  字数/阅读时间按上游 `computeNoteStats` 口径；wikilink 解析 + 点击跳转/创建；
  「发到新会话」：`chat_v2_create_session` + `chat_v2_send_message` 把笔记全文
  发到新对话（真实联动入口）。
- **收藏 / 删除 / 移动 / 新建文件夹 / 重命名**：全部走真实命令 / pref 持久化。
- **E2E**：`lib/features/notes/notes_e2e.dart` 对真机 Host 跑
  create → update → search → list → favorite → delete 全链路。

## 4. 编辑器选型说明（flutter_quill vs 自建）

本批次**未引入 flutter_quill**（pubspec 由集成代理统一管理，依赖清单见交付报告）。
当前自建轻量 Markdown 编辑器（TextField + markdown_lite 预览），覆盖上游日常
编辑能力：标题/列表/引用/代码块/粗斜体/Wikilink。与上游 Milkdown Crepe 的差距
见 §5。协议层数据是纯 markdown（content_md），后续换 flutter_quill 或
markdown_wysiwyg 只需替换编辑器组件，不改协议层。

## 5. 缩水清单（上游有 → 本批次状态）

| 上游能力 | 出处 | 本批次 |
|---|---|---|
| Milkdown Crepe 所见即所得（斜杠菜单、拖拽块、行内格式工具条） | NotesCrepeEditor.tsx | 缩水：纯文本 Markdown 编辑 + 预览 |
| 源码模式 CodeMirror 双视图 | NoteSourceEditor.tsx | 缩水：单一编辑视图（本身即源码） |
| 编辑器租约/多窗口协作 notes_editor_* | noteHostCoordinator.ts | 未实现（单客户端不需要） |
| 冲突检测 expected_updated_at 乐观锁 | useNoteConflict.ts | 未实现（单客户端低并发） |
| 历史版本 notes_history_* | NoteHistoryPanel.tsx | 未实现 |
| 模板 noteTemplates | NotesTemplatePanel.tsx | 未实现 |
| 查找替换 FindReplacePanel | components/ | 未实现 |
| 浮动目录 NoteFloatingToc | components/ | 未实现（预览里有标题层级） |
| 回收站 notes_list_deleted/restore | moveNoteToTrash.ts | 未实现（直接硬删） |
| 引用节点 reference | types/reference | 未实现 |
| 从笔记生成闪卡 | generateCardsFromNote.ts | 未实现（B6 闪卡批次衔接点） |
| 笔记→思维导图 | noteToMindmap.ts | 未实现（B6 思维导图批次衔接点） |
| AI 审阅/diff | aiReview.ts | 未实现 |
| 划词问 AI | quick-assistant | 未实现 |
| 导入导出 notes_import/export | NotesLibraryManager.tsx | 未实现 |
| 附件/资产 notes_save_asset | assets 命令族 | 未实现 |
| 树拖拽排序 manual | notesTreeStore.ts | 缩水：仅固定排序，无拖拽 |
| 反链/出链面板 | notes_get_backlinks | 部分：wikilink 可跳转，反链面板未做 |
