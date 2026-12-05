# DeepStudent 思维导图模块 · Flutter 实现规格（批次1 / b6-mindmap）

上游出处：`/root/deep-student/src/features/mindmap/**`、
`src/features/chat/skills/builtin-tools/mindmap-tools.ts`、
`src/features/mindmap/api/mindmapApi.ts`、`src/features/mindmap/layouts/**`。
协议规格：工程根 `PROTOCOL_NOTES.md`（wire/invoke/emit-js 事件帧）。

## 1. 数据模型（MindMapDocument JSON，version "1.0"）

上游 `types.ts`：

```ts
interface MindMapDocument {
  version: '1.0';
  root: MindMapNode;
  meta: MindMapMeta;            // { createdAt, updatedAt?, theme?, ... }
  associations?: MindMapAssociation[];   // 跨分支关联线 {source,target,label?}
  summaries?: MindMapSummaryBrace[];     // 同父归纳大括号（本批次不渲染）
}
interface MindMapNode {
  id: string; text: string; note?: string;
  children: MindMapNode[];
  collapsed?: boolean; completed?: boolean;
  style?: { bgColor?, textColor?, fontSize?, fontWeight?('normal'|'bold'), ... };
  // 上游还有 blankedRanges/refs/anchors/excerpts/priority/progress/href/images，
  // Flutter v1 解析时保留在 raw map，不参与渲染。
}
```

Flutter 模型（`models.dart`）：
- `MindMapNode.fromJson` 容错解析：`children` 缺失补 `[]`；未知字段丢弃（v1 不保真回写完整 raw）。
- `MindMapNode.toJson` 回写 v1 字段（id/text/note/children/collapsed/completed/style），
  足够 `builtin-mindmap_update` / `mindmap_edit_nodes` 使用。
- `MindMapDocument.parse(String json)` / `serialize()`。

## 2. 布局

上游用 @xyflow/react + 树布局引擎（`layouts/mindmap/TreeLayoutEngine.ts`，左右双向、
按子树高度堆叠、兄弟去重叠、父节点再居中）。Flutter 无第三方依赖（不引 graphview），
`tree_layout.dart` 自建 **经典思维导图左右分布树布局**（等价上游 `tree` 引擎的 mindmap 双向模式）：

- 根居中；一级子节点按序号奇偶分配左/右两侧（上游 Balanced/Tree 同思路）。
- 每个子树高度 = max(节点高, Σ子树高 + 兄弟间距)；同侧先序 DFS 纵向堆叠，父节点垂直居中于子树。
- 节点尺寸按文本长度估算（每行约 14 字符，行高 22，上下 padding 10）。
- 折叠节点（`collapsed=true`）不产出子树占位（对齐上游 data 契约：折叠子树零占位）。
- 输出 `LayoutNode{id,x,y,w,h,side,depth}` + 边列表，纯 Dart、可单测。

边渲染：三次贝塞尔（水平控制点偏移 = dx/2），颜色取子节点 style.bgColor 或灰色，
对齐上游 `CurvedEdge.tsx` 视觉。

## 3. 命令链（与 Host / 对话联动）

上游两条链路：

1. **Tauri 直连命令**（桌面壳）：`vfs_create_mindmap / vfs_get_mindmap(_content) /
   vfs_update_mindmap / vfs_delete_mindmap / vfs_list_mindmaps / vfs_get_mindmap_versions …`
   （`mindmapApi.ts`）。WebUI 网关 `web/server/gateway.ts` **未注册** vfs_* 命令 → 手机端不可直调。
2. **对话内嵌工具**（`mindmap-tools.ts` skill，由 agent 主进程执行）：
   `builtin-mindmap_create / builtin-mindmap_update / builtin-mindmap_edit_nodes /
   builtin-mindmap_delete / builtin-mindmap_versions / builtin-mindmap_diff_versions /
   builtin-mindmap_import`。操作类型 `update_node | add_node | delete_node | move_node`，
   patch 支持 text/note/completed/collapsed/style。回复引用格式 `[思维导图:mv_xxx:标题]`。

Flutter 命令链（`mindmap_api.dart`）：

- **从对话/资料生成**：`chat_v2_send_message` 发送生成指令 prompt → 监听
  `chat_v2_event_<sessionId>`（`plugin:event|listen`，target Any）→ 捕获
  `type=tool_call & phase=end` 且 `toolName` 含 `mindmap` 的 block，取
  `result.toolOutput`（JSON，含 id/versionId）；同时从 assistant `content` 正则抽取
  `[思维导图:(mv_[A-Za-z0-9]+):标题]` 兜底。返回 `MindmapRef{mindmapId?, versionId, title}`。
- **加载内容**：`resource_read { id: <mv_xxx|mm_xxx> }` 直调（上游 learning-resource 工具同名 cmd），
  失败回退：从 toolOutput 直接带出的 content 解析。
- **节点编辑持久化**：`mindmap_edit_nodes { mindmap_id, operations:[…] }` 直调；
  失败回退为把编辑后完整 document 作为 `builtin-mindmap_update` 语义随对话下发（v1 仅本地 + 报告缺口）。
- 直调命令若被网关拒绝（不是 agent 会话），UI 仍可用：全部编辑先落本地内存/文档，
  并给出"未同步到 Host"状态（对齐上游乐观更新 + 冲突提示思路，`MINDMAP_UPDATE_CONFLICT`）。

## 4. UI（`mindmap_page.dart`）

- `InteractiveViewer`（平移/缩放）+ `Stack`：CustomPaint 画边、节点卡片
  （bgColor 圆角、bold、completed 划线、note 灰色小字、折叠徽章 +子树数）。
- 点选节点 → 底部操作条：加子节点 / 改文本 / 删除 / 完成 / 折叠（对齐上游
  MobileNodeToolbar 的移动端操作集精简版）。
- 顶部：从对话生成（输入主题 → 走命令链）、重新布局、加载（输入 mv_/mm_ id）。
- 未经 Host 持久化的编辑显示 "本地未同步" 徽标。

## 5. 测试

- `test/features/mindmap/models_test.dart`：上游样例 JSON（mindmap-tools.ts 的 Python 示例）
  解析/序列化回环、容错（缺 children、未知字段、associations）。
- `test/features/mindmap/tree_layout_test.dart`：左右分配、无重叠、父居中、折叠子树零占位。

## 6. 红线遵守

不改 pubspec.yaml / lib/pages.dart / lib/app/**；依赖零新增（自建布局）。
集成（路由挂载）由集成代理处理：入口 `MindmapPage(client: DsProtocolClient)`。
