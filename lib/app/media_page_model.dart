/// B5-media: 音视频库模型（上游 media-studio/libraryModel.ts 对齐的纯函数）。
///
/// 数据源：`media_library_list`（L18 契约，MediaLibraryItem）。
/// 上游宽松归一化（api.ts normalizeLibraryItem）：camel / snake 均接受。
library;

/// 归一化后的库条目（字段与上游 MediaLibraryItem 对齐，宽松解析）。
class MediaLibraryEntry {
  final String id;
  final String name;
  final String kind; // 'audio' | 'video'
  final String mimeType;
  final bool isLink;
  final List<String> folderPath; // 从根到所在文件夹的名称链
  final int? durationMs;
  final String transcriptStatus;
  final int completedSegments;
  final int totalSegments;
  final int lastPositionMs;
  final bool finished;
  final int updatedAt;

  MediaLibraryEntry({
    required this.id,
    required this.name,
    required this.kind,
    required this.mimeType,
    required this.isLink,
    required this.folderPath,
    this.durationMs,
    required this.transcriptStatus,
    required this.completedSegments,
    required this.totalSegments,
    required this.lastPositionMs,
    required this.finished,
    required this.updatedAt,
  });

  static String? _str(Object? v) => v is String && v.isNotEmpty ? v : null;
  static int? _num(Object? v) =>
      v is int ? v : (v is num ? v.toInt() : (v is String ? int.tryParse(v) : null));

  /// 宽松解析：camelCase / snake_case 双兼容（上游 pick(r, 'x', 'x_y') 语义）。
  static Object? pick(Map r, String a, [String? b]) =>
      r[a] ?? (b != null ? r[b] : null);

  factory MediaLibraryEntry.fromJson(Map json) {
    final transcript = pick(json, 'transcript');
    final progress = pick(json, 'progress');
    final t = transcript is Map ? transcript : const {};
    final p = progress is Map ? progress : const {};
    final mime = _str(pick(json, 'mimeType', 'mime_type')) ?? '';
    final name = _str(pick(json, 'name')) ?? '';
    var kind = _str(pick(json, 'kind')) ?? '';
    if (kind != 'audio' && kind != 'video') {
      kind = mime.startsWith('audio/')
          ? 'audio'
          : mime.startsWith('video/')
              ? 'video'
              : _isAudioExt(name)
                  ? 'audio'
                  : 'video';
    }
    final fp = pick(json, 'folderPath', 'folder_path');
    return MediaLibraryEntry(
      id: _str(pick(json, 'id')) ?? '',
      name: name,
      kind: kind,
      mimeType: mime,
      isLink: pick(json, 'isLink', 'is_link') == true,
      folderPath: fp is List ? fp.whereType<String>().toList() : const [],
      durationMs: _num(pick(json, 'durationMs', 'duration_ms')),
      transcriptStatus: _str(pick(t, 'status')) ?? '',
      completedSegments: _num(pick(t, 'completedSegments', 'completed_segments')) ?? 0,
      totalSegments: _num(pick(t, 'totalSegments', 'total_segments')) ?? 0,
      lastPositionMs: _num(pick(p, 'lastPositionMs', 'last_position_ms')) ?? 0,
      finished: pick(p, 'finished') == true,
      updatedAt: _num(pick(json, 'updatedAt', 'updated_at')) ?? 0,
    );
  }

  static bool _isAudioExt(String name) {
    final ext = name.contains('.')
        ? name.substring(name.lastIndexOf('.') + 1).toLowerCase()
        : '';
    return const ['mp3', 'wav', 'm4a', 'flac', 'ogg', 'aac'].contains(ext);
  }

  bool get hasUsableTranscript =>
      transcriptStatus == 'completed' ||
      (transcriptStatus == 'partial' && completedSegments > 0);

  bool get isWatching => !finished && (lastPositionMs > 0);

  /// 推导 blob 路径：folderPath + name（folderPath 为从根起的文件夹名链）。
  String get derivedPath {
    final dirs = folderPath.where((s) => s.isNotEmpty).toList();
    return '${dirs.isEmpty ? '' : '/${dirs.join('/')}'}/$name';
  }
}

/// 库筛选（上游 MediaLibraryFilter）。
enum MediaFilter { all, watching, untranscribed, transcribed }

bool matchesMediaFilter(MediaLibraryEntry e, MediaFilter f) => switch (f) {
      MediaFilter.watching => e.isWatching,
      MediaFilter.untranscribed => !e.hasUsableTranscript,
      MediaFilter.transcribed => e.hasUsableTranscript,
      MediaFilter.all => true,
    };

bool matchesMediaQuery(MediaLibraryEntry e, String query) {
  final q = query.trim().toLowerCase();
  if (q.isEmpty) return true;
  return e.name.toLowerCase().contains(q) ||
      e.folderPath.any((s) => s.toLowerCase().contains(q));
}

/// 排序：最近活动在前（上游 sortByRecent：lastActivityAt desc, name asc）。
void sortByRecentMedia(List<MediaLibraryEntry> items) {
  items.sort((a, b) {
    final r = b.updatedAt.compareTo(a.updatedAt);
    return r != 0 ? r : a.name.compareTo(b.name);
  });
}

/// 解码 `media_library_list` 结果（宽松：数组或 {items:[…]}）。
List<MediaLibraryEntry> decodeMediaLibrary(Object? decoded) {
  final List raw;
  if (decoded is List) {
    raw = decoded;
  } else if (decoded is Map && decoded['items'] is List) {
    raw = decoded['items'] as List;
  } else {
    return const [];
  }
  return raw
      .whereType<Map>()
      .map(MediaLibraryEntry.fromJson)
      .where((e) => e.id.isNotEmpty && e.name.isNotEmpty)
      .toList();
}
