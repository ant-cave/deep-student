import 'package:flutter_test/flutter_test.dart';

import 'package:ds_flutter_client/features/pdf_deep/pdf_deep_model.dart';

void main() {
  group('翻页导航（pdfPageNavigation.ts 移植）', () {
    test('getSpreadStart 标准配对', () {
      expect(getSpreadStart(1), 1);
      expect(getSpreadStart(2), 1);
      expect(getSpreadStart(3), 3);
      expect(getSpreadStart(4), 3);
    });

    test('getSpreadStart 封面偏移 [1] [2,3] [4,5]', () {
      expect(getSpreadStart(1, coverOffset: true), 1);
      expect(getSpreadStart(2, coverOffset: true), 2);
      expect(getSpreadStart(3, coverOffset: true), 2);
      expect(getSpreadStart(4, coverOffset: true), 4);
    });

    test('双页 next 步进 +2 且对齐行首', () {
      expect(getNextNavigationPage(1, PdfViewMode.dual, 10), 3);
      expect(getNextNavigationPage(2, PdfViewMode.dual, 10), 3);
      expect(getNextNavigationPage(3, PdfViewMode.dual, 10), 5);
    });

    test('双页 next 末 spread 原地返回', () {
      expect(getNextNavigationPage(9, PdfViewMode.dual, 10), 9);
      expect(getNextNavigationPage(10, PdfViewMode.dual, 10), 9);
    });

    test('双页 prev 回上一 spread 首页', () {
      expect(getPrevNavigationPage(3, PdfViewMode.dual, 10), 1);
      expect(getPrevNavigationPage(4, PdfViewMode.dual, 10), 1);
      expect(getPrevNavigationPage(1, PdfViewMode.dual, 10), 1);
    });

    test('封面偏移：spread1(页1) prev → 1；从 spread2 回 1', () {
      expect(getPrevNavigationPage(2, PdfViewMode.dual, 10, coverOffset: true), 1);
      expect(getPrevNavigationPage(3, PdfViewMode.dual, 10, coverOffset: true), 1);
      expect(getPrevNavigationPage(1, PdfViewMode.dual, 10, coverOffset: true), 1);
    });

    test('单页 ±1 边界钳制', () {
      expect(getNextNavigationPage(10, PdfViewMode.single, 10), 10);
      expect(getPrevNavigationPage(1, PdfViewMode.single, 10), 1);
      expect(getNextNavigationPage(5, PdfViewMode.single, 10), 6);
    });

    test('canNavigatePrev/Next', () {
      expect(canNavigatePrev(1, PdfViewMode.single), false);
      expect(canNavigateNext(10, PdfViewMode.single, 10), false);
      expect(canNavigatePrev(3, PdfViewMode.dual), true);
      expect(canNavigateNext(9, PdfViewMode.dual, 10), false);
    });

    test('numPages<=0 原地返回', () {
      expect(getNextNavigationPage(3, PdfViewMode.single, 0), 3);
      expect(getPrevNavigationPage(3, PdfViewMode.dual, 0), 3);
    });
  });

  group('标注列表（pdfAnnotationList.ts 移植）', () {
    PdfHighlight hl(int page, String text,
            {String color = '#ffeb3b', int created = 0, String? comment,
            int coordVersion = 2, List<PdfRect>? rects}) =>
        PdfHighlight(
            id: 'h$page-$created',
            pageIndex: page,
            text: text,
            color: color,
            rects: rects ?? [PdfRect(x: 0, y: 0.5, width: 1, height: 0.02)],
            createdAt: created,
            coordVersion: coordVersion,
            comment: comment);

    test('排序：页码 → 页内 top → createdAt', () {
      final l = sortHighlightsForList([
        hl(2, 'b', created: 2),
        hl(1, 'a', created: 9),
        hl(2, 'a2', created: 1),
      ]);
      expect(l.map((h) => h.id).toList(), ['h1-9', 'h2-1', 'h2-2']);
    });

    test('同页混用坐标版本退回 createdAt', () {
      final l = sortHighlightsForList([
        hl(1, 'pixel', created: 5, coordVersion: 0),
        hl(1, 'rel', created: 2, coordVersion: 2),
      ]);
      expect(l.first.id, 'h1-2');
    });

    test('按页分组', () {
      final g = groupHighlightsByPage(
          sortHighlightsForList([hl(1, 'a'), hl(1, 'b'), hl(3, 'c')]));
      expect(g.length, 2);
      expect(g[0].page, 1);
      expect(g[0].items.length, 2);
      expect(g[1].page, 3);
    });

    test('collectHighlightColors 首见去重（大小写不敏感）', () {
      final colors = collectHighlightColors(
          [hl(1, 'a', color: '#FFEB3B'), hl(2, 'b', color: '#ffeb3b'), hl(3, 'c', color: '#2196f3')]);
      expect(colors, ['#FFEB3B', '#2196f3']);
    });

    test('filterHighlights 颜色 AND 文本', () {
      final src = [
        hl(1, 'hello world', color: '#ffeb3b'),
        hl(2, 'goodbye', color: '#2196f3'),
        hl(3, 'hello again', color: '#2196f3', comment: 'note'),
      ];
      expect(
          filterHighlights(src, AnnotationListFilter(colors: ['#2196F3'])).length, 2);
      expect(
          filterHighlights(src, AnnotationListFilter(query: 'HELLO')).length, 2);
      expect(
          filterHighlights(
                  src, AnnotationListFilter(colors: ['#2196f3'], query: 'note'))
              .length,
          1); // comment 命中
      expect(filterHighlights(src, AnnotationListFilter()).length, 3);
    });

    test('buildAnnotationSummaryMarkdown 按页分组 + 引用块 + 回链', () {
      final md = buildAnnotationSummaryMarkdown(
        highlights: [hl(2, 'line1\nline2', created: 2, comment: ' 重点'), hl(1, 'q', created: 1)],
        sourceId: 'res1',
      );
      expect(md.startsWith('## 第 1 页'), true);
      expect(md.contains('## 第 2 页'), true);
      expect(md.contains('> line1'), true);
      expect(md.contains('> line2'), true);
      expect(md.contains('**批注：**重点'), true); // 上游: '**${commentPrefix}**'+trimmed, 无空格
      expect(md.contains('pdfref://res1?page=2'), true);
      expect(md.contains('—— 摘自《x.pdf》第 2 页'), true);
    });

    test('空列表导出空串', () {
      expect(buildAnnotationSummaryMarkdown(highlights: []), '');
    });

    test('resourceIdFromDstuPath', () {
      expect(resourceIdFromDstuPath('/我的教材/tb_xyz789'), 'tb_xyz789');
      expect(resourceIdFromDstuPath(null), null);
      expect(resourceIdFromDstuPath('/'), null);
    });
  });

  group('书签与引用（dstu_set_metadata 白名单 bookmarks）', () {
    test('PdfBookmark 解析 int 简写与对象', () {
      final l = parseBookmarks([3, {'page': 7, 'label': '重点', 'createdAt': 9}]);
      expect(l[0].page, 3);
      expect(l[1].label, '重点');
    });

    test('buildPdfQuoteHref quote 编码', () {
      expect(buildPdfQuoteHref('s1', 5), 'pdfref://s1?page=5');
      expect(buildPdfQuoteHref('s1', 5, 'a b'),
          'pdfref://s1?page=5&quote=${Uri.encodeComponent('a b')}');
    });

    test('formatSelectionQuoteBlock 多行', () {
      expect(formatSelectionQuoteBlock('a\nb'), '> a\n> b');
      expect(formatSelectionQuoteBlock(''), '>');
    });
  });
}
