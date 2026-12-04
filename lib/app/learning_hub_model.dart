/// Learning Hub pure helpers (unit-testable without widgets).
library;

/// One dstu resource node (upstream src/dstu/types.ts DstuNode).
class DstuNode {
  final String id;
  final String path;
  final String name;
  final String type;
  final int? size;
  final int createdAt;
  final int updatedAt;
  final int? childCount;
  final String previewType;

  DstuNode({
    required this.id,
    required this.path,
    required this.name,
    required this.type,
    this.size,
    required this.createdAt,
    required this.updatedAt,
    this.childCount,
    required this.previewType,
  });

  bool get isFolder => type == 'folder';

  factory DstuNode.fromJson(Map json) {
    final type = json['type'] as String? ?? 'file';
    var pt = json['previewType'] as String? ?? '';
    if (pt.isEmpty) {
      final name = (json['name'] as String? ?? '').toLowerCase();
      if (name.endsWith('.pdf')) {
        pt = 'pdf';
      } else if (name.endsWith('.mp3') || name.endsWith('.wav') || name.endsWith('.m4a')) {
        pt = 'audio';
      } else if (name.endsWith('.mp4') || name.endsWith('.mov') || name.endsWith('.webm')) {
        pt = 'video';
      } else if (name.endsWith('.png') || name.endsWith('.jpg') || name.endsWith('.jpeg') || name.endsWith('.gif') || name.endsWith('.webp')) {
        pt = 'image';
      } else if (name.endsWith('.md') || name.endsWith('.txt') || name.endsWith('.json')) {
        pt = 'markdown';
      }
    }
    return DstuNode(
      id: json['id'] as String? ?? '',
      path: json['path'] as String? ?? '/',
      name: json['name'] as String? ?? '',
      type: type,
      size: json['size'] is int ? json['size'] as int : null,
      createdAt: json['createdAt'] is int ? json['createdAt'] as int : 0,
      updatedAt: json['updatedAt'] is int ? json['updatedAt'] as int : 0,
      childCount: json['childCount'] is int ? json['childCount'] as int : null,
      previewType: pt,
    );
  }
}

/// Finder ordering (upstream finderStore): folders first, then updatedAt desc.
int compareFinderEntries(DstuNode a, DstuNode b) {
  if (a.isFolder != b.isFolder) return a.isFolder ? -1 : 1;
  return b.updatedAt.compareTo(a.updatedAt);
}

/// chat_v2_load_messages_page pagination cursor semantics: nextOffset null ⇒
/// reached the oldest page; an int ⇒ fetch that offset next.
({int? nextOffset, bool reachedOldest}) parsePagination(Object? nextOffset) {
  final next = nextOffset is int ? nextOffset : null;
  return (nextOffset: next, reachedOldest: next == null);
}

/// Streaming scheme mapping for /api/protocol/<scheme>/<path>
/// (upstream platform.ts supportsStreamProtocol + WebUI endpoint usage).
String streamSchemeFor(String previewType) => switch (previewType) {
      'pdf' => 'pdfstream',
      'audio' || 'video' => 'filestream',
      _ => 'asset',
    };
