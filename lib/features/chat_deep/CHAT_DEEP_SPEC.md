# B7-chat 深度 SPEC（上游出处）

## 会话搜索（L04-chat-session.json）
- chat_v2_search_sessions {query, limit?, includeArchived?} → ChatSession[]（标题搜索，含归档开关）
- chat_v2_search_content {query, limit?, dateFrom?, dateTo?, sessionIds?} → ContentSearchResult[]
  （$defs/ContentSearchResult：sessionId/sessionTitle/messageId/blockId/role/snippet/updatedAt）

## 附件（L04 AutoStage 体系）
- chat_v2_stage_context_attachments {sessionId, items:[AutoStageContextAttachmentInput
  {resourceId, sourceId, displayName}]} → AutoStageContextAttachmentsResult
  {expectedItems, observedItems, coverageComplete, truncated, attachments:[AttachmentMeta]}
- e2e 已真机验证：从 dstu 资源选 PDF 暂存到真实会话，observed=expected=1
- 附件选择器（从 vfs 浏览选文件）本批为探针路径，页内选择器 UI 待集成批次接线

## 工具调用展示块（src/features/chat/core/types/block.ts + BLOCK_RENDERING_GUIDE.md）
- block{id, type, status(pending|running|success|error), messageId, content?, toolName?, toolOutput?, error?}
- 工具类 type：tool_call/tool_call_preparing/rag/memory/web_search/academic_search/mcp_tool/image_gen/anki_cards
- UI：ExpansionTile 折叠 chips（状态图标 + toolBlockLabel），展开显示 content/toolOutput/error

## 引用面板
- 会话消息块加载 chat_v2_load_messages_page {sessionId, limit} → {messages, blocks, ...}
  （B2 已实现流式与历史；本模块补工具块展开面板与全文命中跳转来源行）

## 已知缺口
- 附件选择器 UI（从会话页内选 vfs 文件）待接线；引用面板的 pdfref:// 回链点击跳转依赖 PDF 模块路由
- 引用面板（chat_v2_list_sessions_referencing）未展开实现（引用关系图 UI 复杂，本批收敛）
