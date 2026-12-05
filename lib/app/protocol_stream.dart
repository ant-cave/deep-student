/// B4-1: 流式资源 URL 构建（PROTOCOL_NOTES §5）。
///
/// 上游对齐：web/client/bootstrap.ts convertFileSrc —— 用**路径段**传文件路径
/// （`/api/protocol/<scheme>/<encodedPath>`）而不是 `?path=` 查询串（会与后续
/// `?mime=` 冲突）；pdfstream 仅收 PDF（按扩展名/魔法字节校验），filestream 收
/// 音视频等媒体（扩展名白名单），asset 收图片。
library;

/// dstu previewType → 协议 scheme。
String streamSchemeFor(String previewType) => switch (previewType) {
      'pdf' => 'pdfstream',
      'audio' || 'video' => 'filestream',
      'image' || 'markdown' => 'asset',
      _ => 'filestream',
    };

/// 从 WS 地址推导 HTTP 基址（ws://host:port/... → http://host:port）。
String httpBaseFromWsUrl(String wsUrl) {
  final uri = Uri.tryParse(wsUrl);
  if (uri == null || uri.host.isEmpty) return '';
  final scheme = uri.scheme == 'wss' ? 'https' : 'http';
  final port = uri.hasPort ? uri.port : (uri.scheme == 'wss' ? 443 : 80);
  return '$scheme://${uri.host}:$port';
}

/// 构建流式 URL：`<base>/api/protocol/<scheme>/<encodedPath>`。
/// 路径按整段 encodeURIComponent（与上游 bootstrap.ts 第 105 行一致）。
String buildStreamUrl(String httpBase, String scheme, String filePath) {
  final encoded = Uri.encodeComponent(filePath);
  return '$httpBase/api/protocol/$scheme/$encoded';
}

/// 从 blob 路径猜 MIME（filestream 端点按扩展名白名单校验，视频播放器需要）。
String mimeFromPath(String path) {
  final ext = path.contains('.')
      ? path.substring(path.lastIndexOf('.') + 1).toLowerCase()
      : '';
  return switch (ext) {
    'mp4' || 'm4v' || 'webm' => 'video/$ext',
    'mp3' || 'mpeg' => 'audio/mpeg',
    'm4a' => 'audio/mp4',
    'wav' => 'audio/wav',
    'ogg' => 'audio/ogg',
    'aac' => 'audio/aac',
    'flac' => 'audio/flac',
    'mov' => 'video/quicktime',
    'mkv' => 'video/x-matroska',
    'ts' => 'video/mp2t',
    'avi' => 'video/x-msvideo',
    _ => 'application/octet-stream',
  };
}
