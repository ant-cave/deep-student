import 'package:flutter/material.dart';

import '../protocol.dart';
import 'media_page_model.dart';
import 'media_stream_player.dart';
import 'protocol_stream.dart';

/// B5-media: 音视频库页（上游 media-studio MediaLibraryPage 对齐）。
///
/// - `media_library_list` 拉库列表；筛选（全部/在看/未转写/已转写）+ 搜索
/// - 点条目进入播放页：复用 MediaStreamPlayer（filestream HTTP 206 流式，
///   PROTOCOL_NOTES §5；播放地址用 folderPath+name 推导的 blob 路径）
class MediaPage extends StatefulWidget {
  final DsProtocolClient? client;
  const MediaPage({super.key, this.client});

  @override
  State<MediaPage> createState() => _MediaPageState();
}

class _MediaPageState extends State<MediaPage> {
  bool _loading = false;
  String? _error;
  List<MediaLibraryEntry> _items = const [];
  MediaFilter _filter = MediaFilter.all;
  String _query = '';
  String? _playingPath;
  String? _playingName;
  bool _playingIsAudio = false;
  String? _httpBase;

  @override
  void initState() {
    super.initState();
    final ws = widget.client?.wsUrl;
    if (ws != null && ws.isNotEmpty) _httpBase = httpBaseFromWsUrl(ws);
    _load();
  }

  Future<void> _load() async {
    final client = widget.client;
    if (client == null) {
      setState(() => _error = '未连接 Host');
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    final res = await client.invoke('media_library_list', {'limit': 200});
    if (!mounted) return;
    if (res.ok) {
      final items = decodeMediaLibrary(res.decoded);
      sortByRecentMedia(items);
      setState(() {
        _items = items;
        _loading = false;
      });
    } else {
      setState(() {
        _error = res.error ?? '媒体库加载失败';
        _loading = false;
      });
    }
  }

  List<MediaLibraryEntry> get _filtered => _items
      .where((e) => matchesMediaFilter(e, _filter) && matchesMediaQuery(e, _query))
      .toList();

  void _open(MediaLibraryEntry e) {
    setState(() {
      _playingPath = e.derivedPath;
      _playingName = e.name;
      _playingIsAudio = e.kind == 'audio';
    });
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    if (_playingPath != null && _httpBase != null) {
      return Column(
        children: [
          ListTile(
            leading: const BackButton(),
            title: Text(_playingName ?? '',
                maxLines: 1, overflow: TextOverflow.ellipsis),
          ),
          Expanded(
            child: MediaStreamPlayer(
              httpBase: _httpBase!,
              filePath: _playingPath!,
              isAudio: _playingIsAudio,
              title: _playingName,
            ),
          ),
        ],
      );
    }
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  decoration: const InputDecoration(
                    prefixIcon: Icon(Icons.search, size: 20),
                    hintText: '搜索音视频',
                    isDense: true,
                    border: OutlineInputBorder(),
                  ),
                  onChanged: (v) => setState(() => _query = v),
                ),
              ),
              IconButton(onPressed: _load, icon: const Icon(Icons.refresh)),
            ],
          ),
        ),
        SizedBox(
          height: 40,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            children: [
              for (final f in MediaFilter.values)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(switch (f) {
                      MediaFilter.all => '全部',
                      MediaFilter.watching => '在看',
                      MediaFilter.untranscribed => '未转写',
                      MediaFilter.transcribed => '已转写',
                    }),
                    selected: _filter == f,
                    onSelected: (_) => setState(() => _filter = f),
                  ),
                ),
            ],
          ),
        ),
        Expanded(
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : _error != null
                  ? Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(_error!, style: TextStyle(color: scheme.error)),
                          TextButton(onPressed: _load, child: const Text('重试')),
                        ],
                      ),
                    )
                  : _filtered.isEmpty
                      ? Center(child: Text('暂无音视频', style: TextStyle(color: scheme.onSurfaceVariant)))
                      : ListView.builder(
                          itemCount: _filtered.length,
                          itemBuilder: (context, i) {
                            final e = _filtered[i];
                            return ListTile(
                              leading: Icon(e.kind == 'audio'
                                  ? Icons.graphic_eq
                                  : Icons.videocam_outlined),
                              title: Text(e.name, maxLines: 1, overflow: TextOverflow.ellipsis),
                              subtitle: Text(
                                [
                                  if (e.folderPath.isNotEmpty) e.folderPath.join('/'),
                                  e.hasUsableTranscript
                                      ? '已转写 ${e.completedSegments}/${e.totalSegments}'
                                      : '未转写',
                                  if (e.isWatching) '在看',
                                  if (e.finished) '已看完',
                                ].join(' · '),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              trailing: e.isLink
                                  ? const Icon(Icons.link)
                                  : const Icon(Icons.chevron_right),
                              onTap: () => _open(e),
                            );
                          },
                        ),
        ),
      ],
    );
  }
}
