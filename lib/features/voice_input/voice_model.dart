// voice_model.dart — 语音输入数据模型 + 协议解析
// 协议出处（上游只读精读）:
// - contracts/ipc/L18-media-docs.json:
//   voice_input_transcribe(request: VoiceInputTranscribeRequest) -> VoiceInputTranscribeResponse
//   - Request:  {audioBase64(string), mimeType(string), providerId?, model?,
//                configId?, language?}
//   - Response: {text(string), language?, durationMs?(u64), providerId, model}
//   （required 全部：audioBase64/mimeType 为必填，其余 optional）
// - 上游实现: src/voice-input/（controller.ts 录音→转写→插入 target；
//   audio.ts 浏览器 MediaRecorder；types.ts VoiceInputHistoryEntry 等）
// - 移动端降级：Flutter 无浏览器 getUserMedia，且工程零新依赖红线
//   （record 等录音包未引入）→ 不做端上录音，做「音频文件导入→Base64→转写」，
//   转写文本可复制/追加。错误码归一化移植 controller.ts getErrorCode。
// - 历史条目对齐 types.ts VoiceInputHistoryEntry（本地 List 存储）。

/// VoiceInputTranscribeResponse（L18 defs）
class VoiceTranscribeResponse {
  final String text;
  final String? language;
  final int? durationMs;
  final String providerId;
  final String model;

  const VoiceTranscribeResponse({
    required this.text,
    this.language,
    this.durationMs,
    required this.providerId,
    required this.model,
  });

  factory VoiceTranscribeResponse.fromJson(Object? j) {
    final m = (j as Map?)?.cast<String, Object?>() ?? const {};
    return VoiceTranscribeResponse(
      text: (m['text'] ?? '') as String,
      language: m['language'] as String?,
      durationMs: m['durationMs'] is int ? m['durationMs'] as int : null,
      providerId: (m['providerId'] ?? '') as String,
      model: (m['model'] ?? '') as String,
    );
  }

  Map<String, Object?> toJson() => {
        'text': text, 'language': language, 'durationMs': durationMs,
        'providerId': providerId, 'model': model,
      };
}

/// VoiceInputTranscribeRequest 构造（snake_case 字段名与上游 tauriInvoke 一致）
Map<String, Object?> buildTranscribeRequest({
  required String audioBase64,
  required String mimeType,
  String? providerId,
  String? model,
  String? configId,
  String? language,
}) {
  final m = <String, Object?>{
    'audioBase64': audioBase64,
    'mimeType': mimeType,
  };
  void put(String k, String? v) {
    if (v != null && v.isNotEmpty) m[k] = v;
  }

  put('providerId', providerId);
  put('model', model);
  put('configId', configId);
  put('language', language);
  return m;
}

/// VoiceInputHistoryEntry（types.ts）本地历史
class VoiceHistoryEntry {
  final String id;
  final String text;
  final String createdAt;
  final String? providerId;
  final String? model;
  final String? language;
  final int? durationMs;

  const VoiceHistoryEntry({
    required this.id,
    required this.text,
    required this.createdAt,
    this.providerId,
    this.model,
    this.language,
    this.durationMs,
  });

  factory VoiceHistoryEntry.fromResponse(VoiceTranscribeResponse r,
      {String? id}) {
    return VoiceHistoryEntry(
      id: id ?? 'vh_${DateTime.now().millisecondsSinceEpoch}',
      text: r.text,
      createdAt: DateTime.now().toUtc().toIso8601String(),
      providerId: r.providerId,
      model: r.model,
      language: r.language,
      durationMs: r.durationMs,
    );
  }

  Map<String, Object?> toJson() => {
        'id': id, 'text': text, 'createdAt': createdAt,
        if (providerId != null) 'providerId': providerId,
        if (model != null) 'model': model,
        if (language != null) 'language': language,
        if (durationMs != null) 'durationMs': durationMs,
      };

  static VoiceHistoryEntry fromJson(Object? j) {
    final m = (j as Map?)?.cast<String, Object?>() ?? const {};
    return VoiceHistoryEntry(
      id: (m['id'] ?? '') as String,
      text: (m['text'] ?? '') as String,
      createdAt: (m['createdAt'] ?? '') as String,
      providerId: m['providerId'] as String?,
      model: m['model'] as String?,
      language: m['language'] as String?,
      durationMs: m['durationMs'] is int ? m['durationMs'] as int : null,
    );
  }
}

/// mime 类型推断（audio.ts 录音产物是 webm/ogg；导入场景常见 mp3/m4a/wav）
String inferMimeType(String fileName) {
  final lower = fileName.toLowerCase();
  if (lower.endsWith('.mp3')) return 'audio/mpeg';
  if (lower.endsWith('.m4a')) return 'audio/mp4';
  if (lower.endsWith('.wav')) return 'audio/wav';
  if (lower.endsWith('.ogg') || lower.endsWith('.oga')) return 'audio/ogg';
  if (lower.endsWith('.webm')) return 'audio/webm';
  if (lower.endsWith('.flac')) return 'audio/flac';
  return 'audio/mpeg';
}

/// 错误码归一化（controller.ts getErrorCode 移植，移动端子集）
String normalizeVoiceErrorCode(String raw) {
  var trimmed = raw.trim();
  // JSON {"code": "..."} 提取
  if (trimmed.startsWith('{') && trimmed.endsWith('}')) {
    final code = RegExp(r'"code"\s*:\s*"([^"]+)"').firstMatch(trimmed)?.group(1);
    if (code != null && code.trim().isNotEmpty) return code.trim();
  }
  final lower = trimmed.toLowerCase();
  if (lower.isEmpty) return 'transcription-failed';
  if (lower.contains('permission') || lower.contains('notallowederror')) {
    return 'permission-denied';
  }
  if (lower.contains('microphone-busy') || lower.contains('notreadableerror')) {
    return 'microphone-busy';
  }
  if (lower.contains('timeout')) return 'timeout';
  if (lower.contains('429') || lower.contains('rate')) return 'rate-limited';
  if (lower.contains('model-assignment') || lower.contains('assignment-required')) {
    return 'model-assignment-required';
  }
  return 'transcription-failed';
}

/// 历史文本预览（超长截断）
String historyPreview(String text, [int max = 60]) =>
    text.length <= max ? text : '${text.substring(0, max)}…';
