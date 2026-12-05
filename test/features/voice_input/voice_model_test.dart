// voice_model_test.dart — 语音输入模型单测
import 'package:flutter_test/flutter_test.dart';
import 'package:ds_flutter_client/features/voice_input/voice_model.dart';

void main() {
  group('buildTranscribeRequest（L18 VoiceInputTranscribeRequest）', () {
    test('required 字段恒在', () {
      final r = buildTranscribeRequest(audioBase64: 'QUJD', mimeType: 'audio/mpeg');
      expect(r['audioBase64'], 'QUJD');
      expect(r['mimeType'], 'audio/mpeg');
      expect(r.containsKey('providerId'), false);
    });
    test('optional 字段非空才带', () {
      final r = buildTranscribeRequest(
          audioBase64: 'A', mimeType: 'audio/wav',
          providerId: 'openai', model: 'whisper-1', configId: '', language: 'zh');
      expect(r['providerId'], 'openai');
      expect(r['model'], 'whisper-1');
      expect(r['language'], 'zh');
      expect(r.containsKey('configId'), false);
    });
  });

  group('VoiceTranscribeResponse 解析', () {
    test('全字段', () {
      final r = VoiceTranscribeResponse.fromJson({
        'text': '你好世界', 'language': 'zh', 'durationMs': 1234,
        'providerId': 'openai', 'model': 'whisper-1',
      });
      expect(r.text, '你好世界');
      expect(r.durationMs, 1234);
      expect(r.toJson()['durationMs'], 1234);
    });
    test('缺省容错', () {
      final r = VoiceTranscribeResponse.fromJson({'text': 'x'});
      expect(r.providerId, '');
      expect(r.language, isNull);
    });
    test('durationMs 非法类型容错', () {
      final r = VoiceTranscribeResponse.fromJson({'text': 'x', 'durationMs': 'bad'});
      expect(r.durationMs, isNull);
    });
  });

  group('VoiceHistoryEntry（types.ts）', () {
    test('fromResponse + roundtrip', () {
      final r = VoiceTranscribeResponse(
          text: 'hi', language: 'en', durationMs: 5, providerId: 'p', model: 'm');
      final h = VoiceHistoryEntry.fromResponse(r, id: 'fixed');
      expect(h.id, 'fixed');
      final h2 = VoiceHistoryEntry.fromJson(h.toJson());
      expect(h2.text, 'hi');
      expect(h2.model, 'm');
      expect(h2.durationMs, 5);
    });
  });

  group('inferMimeType', () {
    test('常见扩展名', () {
      expect(inferMimeType('a.mp3'), 'audio/mpeg');
      expect(inferMimeType('a.M4A'), 'audio/mp4');
      expect(inferMimeType('a.wav'), 'audio/wav');
      expect(inferMimeType('a.ogg'), 'audio/ogg');
      expect(inferMimeType('a.webm'), 'audio/webm');
      expect(inferMimeType('a.flac'), 'audio/flac');
      expect(inferMimeType('a.unknown'), 'audio/mpeg');
    });
  });

  group('normalizeVoiceErrorCode（controller.ts getErrorCode）', () {
    test('JSON code 提取', () {
      expect(normalizeVoiceErrorCode('{"code":"rate-limited"}'), 'rate-limited');
    });
    test('关键错误归类', () {
      expect(normalizeVoiceErrorCode('NotAllowedError: mic'), 'permission-denied');
      expect(normalizeVoiceErrorCode('timeout after 10s'), 'timeout');
      expect(normalizeVoiceErrorCode('HTTP 429'), 'rate-limited');
      expect(normalizeVoiceErrorCode('model-assignment-required'), 'model-assignment-required');
      expect(normalizeVoiceErrorCode(''), 'transcription-failed');
      expect(normalizeVoiceErrorCode('???'), 'transcription-failed');
    });
  });

  test('historyPreview 截断', () {
    expect(historyPreview('短'), '短');
    expect(historyPreview('a' * 100).length, 61); // 60 + …
  });
}
