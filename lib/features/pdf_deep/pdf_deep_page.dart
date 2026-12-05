// pdf_deep_page.dart — PDF 深度阅读页
// 上游 EnhancedPdfViewer/TextbookPdfViewer 移动形态：页码导航（单/双页 spread）+ 书签 + 标注列表侧栏。
// 书签/标注落点：dstu_set_metadata 白名单字段 bookmarks / highlights（L13）；
// 本页先用协议客户端读写 metadata，无连接时降级为内存态（标注仅本地）。
import 'dart:convert';
import 'dart:io' show HttpClient, HttpException;
import 'dart:typed_data' show BytesBuilder, Uint8List;

import 'package:flutter/material.dart';
import 'package:pdfx/pdfx.dart' as pdfx;

import '../../protocol.dart';
import '../../app/protocol_stream.dart';
import 'pdf_deep_model.dart';

class PdfDeepPage extends StatefulWidget {
  final DsProtocolClient? client;
  final String? httpBase;
  final String? filePath; // Host 侧 PDF 路径（pdfstream scheme）
  const PdfDeepPage({super.key, this.client, this.httpBase, this.filePath});

  @override
  State<PdfDeepPage> createState() => _PdfDeepPageState();
}

class _PdfDeepPageState extends State<PdfDeepPage> {
  pdfx.PdfController? _controller;
  String? _error;
  bool _loading = true;
  int _pages = 0;
  final PdfViewState _view = PdfViewState();
  List<PdfBookmark> _bookmarks = [];
  List<PdfHighlight> _highlights = [];
  bool _showToc = false; // 侧栏：书签/标注
  final _filterQuery = TextEditingController();

  DsProtocolClient? get _client => widget.client;

  @override
  void initState() {
    super.initState();
    _loadDoc();
    _loadMeta();
  }

  @override
  void dispose() {
    _controller?.dispose();
    _filterQuery.dispose();
    super.dispose();
  }

  Future<void> _loadDoc() async {
    final path = widget.filePath;
    if (path == null || widget.httpBase == null) {
      setState(() {
        _loading = false;
        _error = '未指定 PDF 文件（filePath/httpBase）';
      });
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final url = buildStreamUrl(widget.httpBase!, 'pdfstream', path);
      final doc = await pdfx.PdfDocument.openData(await _fetch(url));
      if (!mounted) {
        await doc.close();
        return;
      }
      _pages = doc.pagesCount;
      _controller = pdfx.PdfController(document: Future.value(doc), initialPage: _view.page);
      setState(() => _loading = false);
    } catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = 'PDF 加载失败: $e';
        });
      }
    }
  }

  Future<Uint8List> _fetch(String url) async {
    final hc = HttpClient()..connectionTimeout = const Duration(seconds: 15);
    final req = await hc.getUrl(Uri.parse(url));
    final resp = await req.close();
    if (resp.statusCode != 200 && resp.statusCode != 206) {
      throw HttpException('pdfstream HTTP ${resp.statusCode}');
    }
    final builder = BytesBuilder();
    await for (final chunk in resp) {
      builder.add(chunk);
    }
    return builder.takeBytes();
  }

  /// 书签/标注经 dstu_get_metadata / dstu_set_metadata 白名单字段（L13）
  Future<void> _loadMeta() async {
    final client = _client;
    final path = widget.filePath;
    if (client == null || path == null) return;
    try {
      final r = await client.invoke('dstu_get_metadata', {'path': path});
      if (r.ok && r.decoded is Map) {
        final m = (r.decoded as Map).cast<String, Object?>();
        if (!mounted) return;
        setState(() {
          _bookmarks = parseBookmarks(m['bookmarks']);
          _highlights = m['highlights'] is List
              ? (m['highlights'] as List)
                  .map((e) => PdfHighlight.fromJson(e))
                  .toList()
              : <PdfHighlight>[];
        });
      }
    } catch (_) {
      // metadata 读取失败降级内存态
    }
  }

  Future<void> _saveMeta() async {
    final client = _client;
    final path = widget.filePath;
    if (client == null || path == null) return;
    try {
      await client.invoke('dstu_set_metadata', {
        'path': path,
        'metadata': jsonEncode({
          'bookmarks': _bookmarks.map((b) => b.toJson()).toList(),
          'highlights': _highlights.map((h) => h.toJson()).toList(),
          'readingProgress': {'page': _view.page},
        }),
      });
    } catch (_) {
      // 写失败静默：内存态保留
    }
  }

  int get _page {
    final c = _controller;
    final p = c?.page;
    if (p == null) return _view.page;
    return p;
  }

  void _go(int page) {
    final max = _pages <= 0 ? 1 : _pages;
    final p = page < 1 ? 1 : (page > max ? max : page);
    setState(() => _view.page = p);
    _controller?.jumpToPage(p);
    _saveMeta();
  }

  void _toggleBookmark() {
    final p = _page;
    setState(() {
      if (_bookmarks.any((b) => b.page == p)) {
        _bookmarks = _bookmarks.where((b) => b.page != p).toList();
      } else {
        _bookmarks = [..._bookmarks, PdfBookmark(page: p, createdAt: DateTime.now().millisecondsSinceEpoch)]
          ..sort((a, b) => a.page - b.page);
      }
    });
    _saveMeta();
  }

  void _addHighlight(String text) {
    final p = _page;
    setState(() {
      _highlights = [
        ..._highlights,
        PdfHighlight(
          id: 'hl_${DateTime.now().millisecondsSinceEpoch}',
          pageIndex: p,
          text: text,
          color: '#ffeb3b',
          rects: [PdfRect(x: 0, y: 0.5, width: 1, height: 0.02)],
          createdAt: DateTime.now().millisecondsSinceEpoch,
          coordVersion: 2,
        )
      ];
    });
    _saveMeta();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_pages > 0 ? 'PDF · ${_pageViewLabel()}' : 'PDF'),
        actions: [
          IconButton(
            tooltip: '单/双页',
            onPressed: () => setState(() => _view.viewMode =
                _view.viewMode == PdfViewMode.single
                    ? PdfViewMode.dual
                    : PdfViewMode.single),
            icon: Icon(_view.viewMode == PdfViewMode.single
                ? Icons.auto_stories_outlined
                : Icons.menu_book_outlined),
          ),
          IconButton(
            tooltip: _bookmarks.any((b) => b.page == _page) ? '取消书签' : '加书签',
            onPressed: _pages > 0 ? _toggleBookmark : null,
            icon: Icon(
              _bookmarks.any((b) => b.page == _page)
                  ? Icons.bookmark
                  : Icons.bookmark_border,
            ),
          ),
          IconButton(
            tooltip: '书签/标注',
            onPressed: () => setState(() => _showToc = !_showToc),
            icon: const Icon(Icons.format_list_bulleted),
          ),
        ],
      ),
      body: _showToc ? _buildToc() : _buildReader(),
    );
  }

  String _pageViewLabel() {
    if (_view.viewMode == PdfViewMode.single) return '$_page / $_pages';
    final s = getSpreadStart(_page, coverOffset: _view.coverOffset);
    final b = s + 1;
    return '$s-${b <= _pages ? b : s} / $_pages';
  }

  Widget _buildReader() {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null) {
      return Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(_error!, textAlign: TextAlign.center),
          const SizedBox(height: 12),
          OutlinedButton(onPressed: _loadDoc, child: const Text('重试')),
        ]),
      );
    }
    final c = _controller;
    if (c == null) return const Center(child: Text('未加载文档'));
    return Column(children: [
      Expanded(
        child: pdfx.PdfView(
          controller: c,
          scrollDirection: Axis.vertical,
          onPageChanged: (p) {
            _view.page = p;
          },
        ),
      ),
      SafeArea(
        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          IconButton(
            onPressed: canNavigatePrev(_page, _view.viewMode,
                    coverOffset: _view.coverOffset)
                ? () => _go(getPrevNavigationPage(_page, _view.viewMode, _pages,
                    coverOffset: _view.coverOffset))
                : null,
            icon: const Icon(Icons.chevron_left),
          ),
          Text(_pageViewLabel()),
          IconButton(
            onPressed: canNavigateNext(_page, _view.viewMode, _pages,
                    coverOffset: _view.coverOffset)
                ? () => _go(getNextNavigationPage(_page, _view.viewMode, _pages,
                    coverOffset: _view.coverOffset))
                : null,
            icon: const Icon(Icons.chevron_right),
          ),
        ]),
      ),
    ]);
  }

  Widget _buildToc() {
    final colors = collectHighlightColors(_highlights);
    final filtered = filterHighlights(
        _highlights, AnnotationListFilter(query: _filterQuery.text));
    final sorted = sortHighlightsForList(filtered);
    final groups = groupHighlightsByPage(sorted);
    return DefaultTabController(
      length: 2,
      child: Column(children: [
        const TabBar(tabs: [Tab(text: '书签'), Tab(text: '标注')]),
        Expanded(
          child: TabBarView(children: [
            // 书签
            ListView(children: [
              for (final b in _bookmarks)
                ListTile(
                  leading: const Icon(Icons.bookmark),
                  title: Text(b.label ?? '第 ${b.page} 页'),
                  onTap: () {
                    setState(() => _showToc = false);
                    _go(b.page);
                  },
                  trailing: IconButton(
                    icon: const Icon(Icons.delete_outline),
                    onPressed: () {
                      setState(() => _bookmarks =
                          _bookmarks.where((x) => x.page != b.page).toList());
                      _saveMeta();
                    },
                  ),
                ),
              if (_bookmarks.isEmpty) const ListTile(title: Text('暂无书签')),
            ]),
            // 标注
            Column(children: [
              Padding(
                padding: const EdgeInsets.all(8),
                child: TextField(
                  controller: _filterQuery,
                  decoration: const InputDecoration(
                      hintText: '过滤标注文本/批注', isDense: true, prefixIcon: Icon(Icons.search)),
                  onChanged: (_) => setState(() {}),
                ),
              ),
              if (colors.isNotEmpty)
                Wrap(
                  spacing: 6,
                  children: colors
                      .map((c) => Chip(
                            label: Text(c),
                          ))
                      .toList(),
                ),
              Expanded(
                child: ListView(
                  children: [
                    for (final g in groups) ...[
                      ListTile(title: Text('第 ${g.page} 页', style: const TextStyle(fontWeight: FontWeight.bold))),
                      for (final hl in g.items)
                        ListTile(
                          leading: Container(width: 12, color: Color(int.parse(hl.color.replaceAll('#', '0xff')))),
                          title: Text(hl.text, maxLines: 3, overflow: TextOverflow.ellipsis),
                          subtitle: hl.comment == null ? null : Text('批注：${hl.comment}'),
                          onTap: () {
                            setState(() => _showToc = false);
                            _go(hl.pageIndex + 1); // pageIndex 0-based
                          },
                        ),
                    ],
                    if (groups.isEmpty) const ListTile(title: Text('暂无标注')),
                  ],
                ),
              ),
              SafeArea(
                child: Padding(
                  padding: const EdgeInsets.all(8),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    OutlinedButton.icon(
                      onPressed: () => _addHighlight('（当前页标注）'),
                      icon: const Icon(Icons.edit_note),
                      label: Text('标注当前页（第 $_page 页）'),
                    ),
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      onPressed: _highlights.isEmpty
                          ? null
                          : () => _exportSummary(context),
                      icon: const Icon(Icons.ios_share),
                      label: const Text('导出批注汇总 Markdown'),
                    ),
                  ]),
                ),
              ),
            ]),
          ]),
        ),
      ]),
    );
  }

  void _exportSummary(BuildContext context) {
    final md = buildAnnotationSummaryMarkdown(
      highlights: _highlights,
      sourceId: resourceIdFromDstuPath(widget.filePath),
    );
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('批注汇总'),
        content: SingleChildScrollView(child: SelectableText(md)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('关闭')),
        ],
      ),
    );
  }
}
