import 'package:flutter/material.dart';

import '../protocol.dart';
import 'learning_hub_model.dart';
import 'media_stream_player.dart';
import 'pdf_stream_reader.dart';
import '../features/pdf_deep/pdf_deep_page.dart';
import 'protocol_stream.dart';

/// Learning Hub（资料库）页 (B3)：文件访达 + 文档预览。
///
/// 交互结构对齐上游 `src/features/learning-hub`（LearningHubPage：资源访达 +
/// 应用启动器；移动端为两屏滑动：左文件视图 → 右应用内容）：
/// - 根目录浏览（dstu_list '/'）+ 逐级进入文件夹 + 面包屑返回
/// - 列表项：类型图标 + 名称 + 更新时间；文件夹可进入，文件可预览
/// - 文本/markdown 类用 dstu_get_content 拉全文渲染；pdf/媒体走
///   `/api/protocol/<scheme>/<path>` HTTP 206 流式端点（PROTOCOL_NOTES §5），
///   B4-1 接入真实 PDF 阅读器（pdfx）与音视频播放器（video_player）
/// - 页内返回：预览 → 列表（shell 顶栏返回箭头回 chat-v2）
class LearningHubPage extends StatefulWidget {
  final DsProtocolClient? client;
  const LearningHubPage({super.key, this.client});

  @override
  State<LearningHubPage> createState() => _LearningHubPageState();
}

class _LearningHubPageState extends State<LearningHubPage> {
  bool _loading = false;
  String? _error;
  final List<DstuNode> _entries = [];
  final List<String> _crumbs = ['/'];
  String? _httpBase;

  // Preview state
  String? _previewPath;
  String? _previewName;
  String? _previewType; // dstu previewType-ish
  String? _previewText;
  String? _previewUrl; // blob 路径（传给流式阅读器/播放器）
  String? _previewError;
  bool _previewLoading = false;

  @override
  void initState() {
    super.initState();
    _deriveHttpBase();
    _loadDir('/');
  }

  /// HTTP base from the WS url: ws://host:port/... → http://host:port.
  void _deriveHttpBase() {
    final ws = widget.client?.wsUrl;
    if (ws == null || ws.isEmpty) return;
    _httpBase = httpBaseFromWsUrl(ws);
  }

  Future<void> _loadDir(String path) async {
    final client = widget.client;
    if (client == null) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    final res = await client.invoke('dstu_list', {'path': path});
    if (!mounted) return;
    if (res.ok && res.decoded is List) {
      final nodes = (res.decoded! as List)
          .whereType<Map>()
          .map(DstuNode.fromJson)
          .toList();
      // Upstream finder ordering: folders first, then by updatedAt desc.
      nodes.sort(compareFinderEntries);
      setState(() {
        _entries
          ..clear()
          ..addAll(nodes);
        _loading = false;
      });
    } else {
      setState(() {
        _error = res.error ?? '目录加载失败';
        _loading = false;
      });
    }
  }

  void _enter(DstuNode node) {
    if (node.isFolder) {
      setState(() => _crumbs.add(node.path));
      _loadDir(node.path);
    } else {
      _openPreview(node);
    }
  }

  bool _popCrumb() {
    if (_previewPath != null) {
      setState(() {
        _previewPath = null;
        _previewText = null;
        _previewUrl = null;
        _previewError = null;
      });
      return true;
    }
    if (_crumbs.length > 1) {
      setState(() => _crumbs.removeLast());
      _loadDir(_crumbs.last);
      return true;
    }
    return false;
  }

  Future<void> _openPreview(DstuNode node) async {
    final client = widget.client;
    if (client == null) return;
    setState(() {
      _previewPath = node.path;
      _previewName = node.name;
      _previewType = node.previewType;
      _previewText = null;
      _previewUrl = null;
      _previewError = null;
      _previewLoading = true;
    });
    final pt = node.previewType;
    if (pt == 'pdf' || pt == 'audio' || pt == 'video' || pt == 'image') {
      // Streaming via the HTTP 206 protocol endpoint (PROTOCOL_NOTES §5):
      // resolve the VFS blob path first (vfs_get_file_blob_path), then build
      // /api/protocol/<scheme>/<encodedPath>. pdfstream for pdf, filestream
      // for media, asset for images.
      final res = await client.invoke('vfs_get_file_blob_path', {'id': node.id});
      if (!mounted) return;
      if (res.ok && res.decoded is String && (res.decoded as String).isNotEmpty) {
        setState(() {
          _previewUrl = res.decoded as String;
          _previewLoading = false;
        });
      } else {
        setState(() {
          _previewError = res.error ?? '文件流地址解析失败';
          _previewLoading = false;
        });
      }
      return;
    }
    // Text-ish content: full text via dstu_get_content.
    final res = await client.invoke('dstu_get_content', {'path': node.path});
    if (!mounted) return;
    if (res.ok && res.decoded is String) {
      setState(() {
        _previewText = res.decoded as String;
        _previewLoading = false;
      });
    } else {
      setState(() {
        _previewError = res.error ?? '内容加载失败';
        _previewLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    if (widget.client == null) {
      return Center(child: Text('未连接 Host', style: TextStyle(color: scheme.onSurfaceVariant)));
    }
    if (_previewPath != null) return _buildPreview(context, scheme);
    return _buildBrowser(context, scheme);
  }

  // ---------------------------------------------------------------- browser

  Widget _buildBrowser(BuildContext context, ColorScheme scheme) {
    return Column(children: [
      // Breadcrumb bar (upstream MobileBreadcrumb).
      Padding(
        padding: const EdgeInsets.fromLTRB(12, 4, 12, 4),
        child: Row(children: [
          if (_crumbs.length > 1)
            IconButton(
              icon: const Icon(Icons.arrow_back_ios_new, size: 16),
              onPressed: _popCrumb,
            ),
          Expanded(
            child: Text(
              _crumbs.length == 1 ? '全部资源' : _crumbs.last.split('/').where((s) => s.isNotEmpty).last,
              style: TextStyle(fontSize: 14, color: scheme.onSurfaceVariant),
              overflow: TextOverflow.ellipsis,
            ),
          ),
          IconButton(
            icon: const Icon(Icons.refresh, size: 18),
            onPressed: () => _loadDir(_crumbs.last),
          ),
        ]),
      ),
      Divider(height: 1, color: scheme.outlineVariant.withValues(alpha: 0.4)),
      Expanded(
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : _error != null
                ? Center(child: Text(_error!, style: TextStyle(color: scheme.error)))
                : _entries.isEmpty
                    ? Center(child: Text('空目录', style: TextStyle(color: scheme.onSurfaceVariant)))
                    : RefreshIndicator(
                        onRefresh: () => _loadDir(_crumbs.last),
                        child: ListView.builder(
                          itemCount: _entries.length,
                          itemBuilder: (context, i) {
                            final n = _entries[i];
                            return ListTile(
                              leading: Icon(
                                _iconFor(n),
                                size: 22,
                                color: n.isFolder ? scheme.primary : scheme.onSurfaceVariant,
                              ),
                              title: Text(n.name,
                                  maxLines: 1, overflow: TextOverflow.ellipsis),
                              subtitle: Text(
                                n.isFolder
                                    ? (n.childCount != null ? '${n.childCount} 项' : '文件夹')
                                    : _formatTime(n.updatedAt),
                                style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
                              ),
                              trailing: n.isFolder
                                  ? const Icon(Icons.chevron_right, size: 18)
                                  : null,
                              onTap: () => _enter(n),
                            );
                          },
                        ),
                      ),
      ),
    ]);
  }

  IconData _iconFor(DstuNode n) {
    if (n.isFolder) return Icons.folder_outlined;
    return switch (n.previewType) {
      'pdf' => Icons.picture_as_pdf_outlined,
      'audio' => Icons.headphones_outlined,
      'video' => Icons.movie_outlined,
      'image' => Icons.image_outlined,
      'markdown' => Icons.description_outlined,
      _ => Icons.insert_drive_file_outlined,
    };
  }

  String _formatTime(int ms) {
    final t = DateTime.fromMillisecondsSinceEpoch(ms);
    final now = DateTime.now();
    final diff = now.difference(t);
    if (diff.inDays < 1) return '今天';
    if (diff.inDays < 7) return '${diff.inDays} 天前';
    return '${t.year}-${t.month.toString().padLeft(2, '0')}-${t.day.toString().padLeft(2, '0')}';
  }

  // ---------------------------------------------------------------- preview

  Widget _buildPreview(BuildContext context, ColorScheme scheme) {
    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(8, 4, 12, 4),
        child: Row(children: [
          IconButton(
            icon: const Icon(Icons.arrow_back_ios_new, size: 16),
            onPressed: _popCrumb,
          ),
          Expanded(
            child: Text(_previewName ?? '',
                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                overflow: TextOverflow.ellipsis),
          ),
        ]),
      ),
      Divider(height: 1, color: scheme.outlineVariant.withValues(alpha: 0.4)),
      Expanded(
        child: _previewLoading
            ? const Center(child: CircularProgressIndicator())
            : _previewError != null
                ? Center(child: Text(_previewError!, style: TextStyle(color: scheme.error)))
                : _previewText != null
                    ? SingleChildScrollView(
                        padding: const EdgeInsets.all(16),
                        child: SelectableText(
                          _previewText!,
                          style: TextStyle(fontSize: 15, height: 1.5, color: scheme.onSurface),
                        ),
                      )
                    : _previewUrl != null
                        ? (_previewType == 'pdf' && widget.client != null
                            // B7-pdf 深度阅读：有 client 时走深度页（书签/标注/双页），否则回落基础阅读器
                            ? PdfDeepPage(
                                key: ValueKey(_previewUrl),
                                client: widget.client,
                                httpBase: _httpBase,
                                filePath: _previewUrl,
                              )
                            : _StreamingPreview(
                            httpBase: _httpBase ?? '',
                            filePath: _previewUrl!,
                            kind: _previewType ?? '',
                            name: _previewName,
                          ))
                        : Center(child: Text('该类型暂不支持预览', style: TextStyle(color: scheme.onSurfaceVariant))),
      ),
    ]);
  }
}

/// Streaming preview over the HTTP 206 endpoint (B4-1): pdfx PDF reader for
/// pdf, video_player for audio/video, InteractiveViewer image, text fallback.
class _StreamingPreview extends StatelessWidget {
  final String httpBase;
  final String filePath;
  final String kind;
  final String? name;
  const _StreamingPreview({
    required this.httpBase,
    required this.filePath,
    required this.kind,
    this.name,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    if (httpBase.isEmpty) {
      return Center(child: Text('无法解析 Host HTTP 地址', style: TextStyle(color: scheme.error)));
    }
    if (kind == 'pdf') {
      return PdfStreamReader(httpBase: httpBase, filePath: filePath);
    }
    if (kind == 'audio' || kind == 'video') {
      return MediaStreamPlayer(
        httpBase: httpBase,
        filePath: filePath,
        isAudio: kind == 'audio',
        title: name,
      );
    }
    if (kind == 'image') {
      final url = buildStreamUrl(httpBase, streamSchemeFor(kind), filePath);
      return InteractiveViewer(
        child: Image.network(url, fit: BoxFit.contain, errorBuilder: (_, __, ___) => _fallback(context, scheme)),
      );
    }
    return Center(child: Text('该类型暂不支持预览', style: TextStyle(color: scheme.onSurfaceVariant)));
  }

  Widget _fallback(BuildContext context, ColorScheme scheme) =>
      Center(child: Text('加载失败', style: TextStyle(color: scheme.error)));
}
