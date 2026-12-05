# B7-pdf 深度 SPEC（上游出处）

## 纯函数内核（移植自上游 src/features/pdf/，全部带出处单测）
- 翻页导航 pdfPageNavigation.ts：getSpreadStart（标准 [1,2][3,4] 奇数行首 / 封面偏移 [1][2,3][4,5] 偶数行首）、
  getPrev/NextNavigationPage（双页 spread ±2 步进、末 spread 原地）、canNavigatePrev/Next
- 标注列表 pdfAnnotationList.ts：sortHighlightsForList（页码→页内 top→createdAt；同页混坐标版本退回 createdAt）、
  groupHighlightsByPage、collectHighlightColors（首见去重）、filterHighlights（颜色+文本 AND，匹配 text+comment）
- 汇总导出 pdfAnnotationList.ts S2/S4 + pdfSelectionActions.ts：buildAnnotationSummaryMarkdown
  （页分组 → 引用块 > → **批注：**+comment → 来源行 pdfref://sourceId?page=N&quote=…）、
  buildPdfQuoteHref、formatSelectionQuoteBlock、resourceIdFromDstuPath

## 数据落点（L13-vfs-api）
- 书签/高亮/阅读进度：dstu_set_metadata {path, metadata:对象}（serde_json::Value，非字符串）白名单字段
  bookmarks / highlights / readingProgress；读回 dstu_get {path} → node.metadata（无 dstu_get_metadata 命令）
- PDF 文件流：/api/protocol/pdfstream/<encodeURIComponent(vfs_get_file_blob_path(id))>（B4 已验证形态）

## UI（pdf_deep_page.dart，pdfx 渲染）
- 顶栏：单/双页切换、书签 toggle、书签/标注侧栏
- 底栏：prev/next（双页 spread 步进）+ 页码指示
- 侧栏：书签列表（跳页/删除）｜标注列表（文本过滤、颜色 chips、跳回链页）+ 导出批注汇总 Markdown

## 已知缺口
- 文本选择划词标注依赖 pdfx 的文本层，本批只支持「手动添加当前页标注」入口（划词选择交互待后续）
- PDF 内嵌书签目录（outline）pdfx 未暴露，用用户书签替代
- 双页渲染为单页顺序滑动（pdfx 无 spread 布局），页码导航语义已按 spread 对齐
