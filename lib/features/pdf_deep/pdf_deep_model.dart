// pdf_deep_model.dart — PDF 深度阅读纯函数内核
// 上游出处（只读精读 src/features/pdf/）：
// - pdfPageNavigation.ts：双页 spread 翻页纯函数（getSpreadStart/getPrev/getNext/canNavigate*）
// - pdfAnnotationList.ts：标注排序(页码→页内top→createdAt)/按页分组/颜色+文本过滤/汇总 Markdown 导出
// - pdfViewState.ts：视图状态按文档持久化（本端简化为内存 map + 注释说明落点差异）
// - pdfSelectionActions.ts：buildPdfQuoteHref / formatSelectionQuoteBlock
import 'dart:convert';

enum PdfViewMode { single, dual }

/// 页码所在 spread 的首页（pdfPageNavigation.ts getSpreadStart）
/// 标准配对 [1,2] [3,4]…奇数页为行首；封面偏移 [1] [2,3] [4,5]…偶数页为行首。
int getSpreadStart(int page, {bool coverOffset = false}) {
  if (coverOffset) {
    if (page <= 1) return 1;
    return page - (page % 2 == 1 ? 1 : 0);
  }
  return page - ((page - 1) % 2);
}

int _lastSpreadStart(int numPages, bool coverOffset) =>
    getSpreadStart(numPages, coverOffset: coverOffset).clamp(1, 1 << 31);

/// 上一页目标：单页 -1；双页回上一 spread 首页
int getPrevNavigationPage(int currentPage, PdfViewMode viewMode, int numPages,
    {bool coverOffset = false}) {
  if (numPages <= 0) return currentPage;
  if (viewMode == PdfViewMode.dual) {
    final start = getSpreadStart(currentPage, coverOffset: coverOffset);
    if (coverOffset && start == 2) return 1;
    return (start - 2).clamp(1, 1 << 31);
  }
  return currentPage.clamp(1, numPages) - 1 < 1
      ? 1
      : currentPage.clamp(1, numPages) - 1;
}

/// 下一页目标：单页 +1；双页跳下一 spread 首页（末 spread 原地返回）
int getNextNavigationPage(int currentPage, PdfViewMode viewMode, int numPages,
    {bool coverOffset = false}) {
  if (numPages <= 0) return currentPage;
  if (viewMode == PdfViewMode.dual) {
    final start = getSpreadStart(currentPage, coverOffset: coverOffset);
    final next = (coverOffset && start == 1) ? 2 : start + 2;
    return next > _lastSpreadStart(numPages, coverOffset)
        ? _lastSpreadStart(numPages, coverOffset)
        : next;
  }
  return currentPage.clamp(1, numPages) + 1 > numPages
      ? numPages
      : currentPage.clamp(1, numPages) + 1;
}

bool canNavigatePrev(int currentPage, PdfViewMode viewMode,
        {bool coverOffset = false}) =>
    viewMode == PdfViewMode.dual
        ? getSpreadStart(currentPage, coverOffset: coverOffset) > 1
        : currentPage > 1;

bool canNavigateNext(int currentPage, PdfViewMode viewMode, int numPages,
        {bool coverOffset = false}) =>
    numPages <= 0
        ? false
        : viewMode == PdfViewMode.dual
            ? getSpreadStart(currentPage, coverOffset: coverOffset) <
                _lastSpreadStart(numPages, coverOffset)
            : currentPage < numPages;

// ============================================================================
// 标注（pdfAnnotationList.ts）
// ============================================================================

class PdfHighlight {
  final String id;
  final int pageIndex;
  final String text;
  final String color;
  final List<PdfRect> rects;
  final int createdAt;
  final int coordVersion; // 2 = 0-1 相对坐标；0 = 历史像素
  final String? comment;
  final int? updatedAt;
  PdfHighlight({
    required this.id,
    required this.pageIndex,
    required this.text,
    required this.color,
    required this.rects,
    required this.createdAt,
    this.coordVersion = 0,
    this.comment,
    this.updatedAt,
  });

  factory PdfHighlight.fromJson(Object? j) {
    final m = (j as Map?)?.cast<String, Object?>() ?? const {};
    return PdfHighlight(
      id: (m['id'] ?? '') as String,
      pageIndex: (m['pageIndex'] ?? 0) as int,
      text: (m['text'] ?? '') as String,
      color: (m['color'] ?? '#ffeb3b') as String,
      rects: m['rects'] is List
          ? (m['rects'] as List)
              .map((r) => PdfRect.fromJson(r))
              .toList()
          : <PdfRect>[],
      createdAt: (m['createdAt'] ?? 0) as int,
      coordVersion: (m['coordVersion'] ?? 0) as int,
      comment: m['comment'] as String?,
      updatedAt: m['updatedAt'] as int?,
    );
  }

  Map<String, Object?> toJson() => {
        'id': id,
        'pageIndex': pageIndex,
        'text': text,
        'color': color,
        'rects': rects.map((r) => r.toJson()).toList(),
        'createdAt': createdAt,
        if (coordVersion != 0) 'coordVersion': coordVersion,
        if (comment != null) 'comment': comment,
        if (updatedAt != null) 'updatedAt': updatedAt,
      };
}

class PdfRect {
  final double x, y, width, height;
  PdfRect({required this.x, required this.y, required this.width, required this.height});

  factory PdfRect.fromJson(Object? j) {
    final m = (j as Map?)?.cast<String, Object?>() ?? const {};
    double d(String k) => (m[k] is num) ? (m[k] as num).toDouble() : 0.0;
    return PdfRect(x: d('x'), y: d('y'), width: d('width'), height: d('height'));
  }

  Map<String, Object?> toJson() =>
      {'x': x, 'y': y, 'width': width, 'height': height};
}

/// 页内排序键：首个矩形最小 top（无 rects 排到页尾）
double _topOf(PdfHighlight hl) {
  if (hl.rects.isEmpty) return double.infinity;
  var min = double.infinity;
  for (final r in hl.rects) {
    if (r.y < min) min = r.y;
  }
  return min;
}

/// 阅读顺序排序：页码升序 → 页内 top 升序 → createdAt 兜底。
/// 同页混用坐标版本时 top 尺度不同，退回 createdAt 保证确定性。
List<PdfHighlight> sortHighlightsForList(List<PdfHighlight> highlights) {
  final l = [...highlights];
  l.sort((a, b) {
    if (a.pageIndex != b.pageIndex) return a.pageIndex - b.pageIndex;
    if ((a.coordVersion) == (b.coordVersion)) {
      final ta = _topOf(a), tb = _topOf(b);
      if (ta < tb) return -1;
      if (tb < ta) return 1;
    }
    return a.createdAt - b.createdAt;
  });
  return l;
}

class HighlightPageGroup {
  final int page;
  final List<PdfHighlight> items;
  HighlightPageGroup({required this.page, required this.items});
}

/// 按页分组（输入应已排序）
List<HighlightPageGroup> groupHighlightsByPage(List<PdfHighlight> highlights) {
  final groups = <HighlightPageGroup>[];
  for (final hl in highlights) {
    final last = groups.isNotEmpty ? groups.last : null;
    if (last != null && last.page == hl.pageIndex) {
      last.items.add(hl);
    } else {
      groups.add(HighlightPageGroup(page: hl.pageIndex, items: [hl]));
    }
  }
  return groups;
}

class AnnotationListFilter {
  final List<String> colors; // 空 = 不按颜色过滤
  final String query; // 大小写不敏感包含；空白 = 不过滤
  AnnotationListFilter({this.colors = const [], this.query = ''});
}

String _normColor(String c) => c.trim().toLowerCase();

/// 列表实际出现过的颜色（首见顺序去重）——chips 数据源
List<String> collectHighlightColors(List<PdfHighlight> highlights) {
  final seen = <String>{};
  final colors = <String>[];
  for (final hl in highlights) {
    final key = _normColor(hl.color);
    if (seen.contains(key)) continue;
    seen.add(key);
    colors.add(hl.color);
  }
  return colors;
}

/// 颜色 + 文本双条件过滤（AND），保持输入顺序
List<PdfHighlight> filterHighlights(
    List<PdfHighlight> highlights, AnnotationListFilter filter) {
  final colorSet = filter.colors.isNotEmpty
      ? filter.colors.map(_normColor).toSet()
      : null;
  final query = filter.query.trim().toLowerCase();
  if (colorSet == null && query.isEmpty) return [...highlights];
  return highlights.where((hl) {
    if (colorSet != null && !colorSet.contains(_normColor(hl.color))) {
      return false;
    }
    if (query.isNotEmpty) {
      final inText = hl.text.toLowerCase().contains(query);
      final inComment = hl.comment?.toLowerCase().contains(query) ?? false;
      if (!inText && !inComment) return false;
    }
    return true;
  }).toList();
}

// ============================================================================
// 来源回链与汇总导出（pdfSelectionActions.ts + pdfAnnotationList.ts S2/S4）
// ============================================================================

/// pdfref://sourceId?page=N 与 quote 参数
String buildPdfQuoteHref(String sourceId, int page, [String? quote]) {
  final q = quote == null || quote.isEmpty
      ? ''
      : '&quote=${Uri.encodeComponent(quote)}';
  return 'pdfref://$sourceId?page=$page$q';
}

/// 引用块（> 前缀；多行逐行加 >）
String formatSelectionQuoteBlock(String text) {
  final t = text.trim();
  if (t.isEmpty) return '>';
  return t.split('\n').map((line) => '> $line').join('\n');
}

/// DSTU resourcePath 末段资源 id
String? resourceIdFromDstuPath(String? resourcePath) {
  if (resourcePath == null) return null;
  final segs = resourcePath.split('/').where((s) => s.isNotEmpty).toList();
  return segs.isEmpty ? null : segs.last;
}

/// 来源行：有 sourceId → markdown 回链；否则纯文本降级
String buildAnnotationSourceLine(
    {required String label, String? sourceId, required int page, String? quote}) {
  if (sourceId == null || sourceId.isEmpty) return label;
  return '[$label](${buildPdfQuoteHref(sourceId, page, quote)})';
}

/// 批注汇总 Markdown：按页分组，每条 = 引用块 + 批注笔记 + 来源回链行；空列表返回空串
String buildAnnotationSummaryMarkdown({
  required List<PdfHighlight> highlights,
  String? sourceId,
  String Function(int page)? pageHeading,
  String Function(int page)? sourceLine,
  String commentPrefix = '批注：',
}) {
  final sorted = sortHighlightsForList(highlights);
  if (sorted.isEmpty) return '';
  final ph = pageHeading ?? (int p) => '第 $p 页';
  final sl = sourceLine ?? (int p) => '—— 摘自《x.pdf》第 $p 页';
  final groups = groupHighlightsByPage(sorted);
  final sections = <String>[];
  for (final g in groups) {
    final lines = <String>['## ${ph(g.page)}'];
    for (final hl in g.items) {
      lines
        ..add('')
        ..add(formatSelectionQuoteBlock(hl.text));
      final c = hl.comment?.trim();
      if (c != null && c.isNotEmpty) {
        lines..add('')..add('**$commentPrefix**$c');
      }
      lines
        ..add('')
        ..add(buildAnnotationSourceLine(
            label: sl(g.page), sourceId: sourceId, page: g.page, quote: hl.text));
    }
    sections.add(lines.join('\n'));
  }
  return '${sections.join('\n\n')}\n';
}

// ============================================================================
// 书签（L13 dstu_set_metadata 白名单字段 bookmarks）
// ============================================================================

/// 上游白名单落库字段 bookmarks（dstu_set_metadata；任意自定义字段不会回读）
class PdfBookmark {
  final int page;
  final String? label;
  final int createdAt;
  PdfBookmark({required this.page, this.label, required this.createdAt});

  factory PdfBookmark.fromJson(Object? j) {
    if (j is int) return PdfBookmark(page: j, createdAt: 0);
    final m = (j as Map?)?.cast<String, Object?>() ?? const {};
    return PdfBookmark(
      page: (m['page'] ?? 0) as int,
      label: m['label'] as String?,
      createdAt: (m['createdAt'] ?? 0) as int,
    );
  }

  Map<String, Object?> toJson() => {
        'page': page,
        if (label != null) 'label': label,
        'createdAt': createdAt,
      };
}

List<PdfBookmark> parseBookmarks(Object? j) => j is List
    ? j.map((e) => PdfBookmark.fromJson(e)).toList()
    : <PdfBookmark>[];

/// 视图状态（pdfViewState.ts PdfViewState；本端按 resourcePath 内存持久化）
class PdfViewState {
  String zoomMode; // custom|fitWidth|fitPage|actualSize
  double scale;
  PdfViewMode viewMode;
  bool coverOffset;
  int page;
  PdfViewState({
    this.zoomMode = 'fitWidth',
    this.scale = 1.0,
    this.viewMode = PdfViewMode.single,
    this.coverOffset = false,
    this.page = 1,
  });
}

Map<String, Object?> decodeJsonObj(String json) =>
    (jsonDecode(json) as Map).cast<String, Object?>();
