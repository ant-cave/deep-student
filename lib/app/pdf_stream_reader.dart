import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:pdfx/pdfx.dart' as pdfx;

import 'protocol_stream.dart';

/// B4-1: PDF 阅读器（pdfx 渲染，HTTP 206 pdfstream 端点拉流）。
///
/// 交互对齐上游 PDF 阅读器移动形态：
/// - 顶部页码指示 `n / total`（上游移动端 PDF 顶栏）
/// - 连续翻页（上游默认 continuous；pdfx 用页滑动 + 页码回调）
/// - 双指缩放（pdfx 内置 photo_view 缩放）
/// - 加载/错误态与重试
class PdfStreamReader extends StatefulWidget {
  final String httpBase;
  final String filePath;

  const PdfStreamReader({
    super.key,
    required this.httpBase,
    required this.filePath,
  });

  @override
  State<PdfStreamReader> createState() => _PdfStreamReaderState();
}

class _PdfStreamReaderState extends State<PdfStreamReader> {
  pdfx.PdfController? _controller;
  String? _error;
  bool _loading = true;
  int _pages = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant PdfStreamReader old) {
    super.didUpdateWidget(old);
    if (old.filePath != widget.filePath) _reload();
  }

  Future<void> _load() async {
    _disposeController();
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final url = buildStreamUrl(widget.httpBase, 'pdfstream', widget.filePath);
      final hc = HttpClient()..connectionTimeout = const Duration(seconds: 15);
      final req = await hc.getUrl(Uri.parse(url));
      final resp = await req.close();
      if (resp.statusCode != 200) {
        throw HttpException('pdfstream HTTP ${resp.statusCode}');
      }
      final bytes = await resp.fold<Uint8List>(
        Uint8List(0), (acc, chunk) => Uint8List.fromList([...acc, ...chunk]),
      );
      final doc = await pdfx.PdfDocument.openData(bytes);
      if (!mounted) {
        await doc.close();
        return;
      }
      _pages = doc.pagesCount;
      setState(() {
        _controller = pdfx.PdfController(document: Future.value(doc));
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'PDF 加载失败：$e';
        _loading = false;
      });
    }
  }

  void _reload() => _load();

  void _disposeController() {
    _controller?.dispose();
    _controller = null;
  }

  @override
  void dispose() {
    _disposeController();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null) {
      return Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.picture_as_pdf, size: 44, color: scheme.onSurfaceVariant),
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Text(_error!, textAlign: TextAlign.center,
                style: TextStyle(color: scheme.error, fontSize: 13)),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            icon: const Icon(Icons.refresh, size: 18),
            label: const Text('重试'),
            onPressed: _load,
          ),
        ]),
      );
    }
    final c = _controller!;
    return Column(children: [
      // 页码指示条（上游移动端 PDF 顶栏形态）。
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: ValueListenableBuilder<int>(
          valueListenable: c.pageListenable,
          builder: (_, p, __) => Text('$p / $_pages',
              style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant)),
        ),
      ),
      Expanded(
        child: pdfx.PdfView(
          controller: c,
          // 上游移动端默认垂直连续滚动；pdfx 页滑动模式配 vertical 轴。
          scrollDirection: Axis.vertical,

        ),
      ),
    ]);
  }
}
