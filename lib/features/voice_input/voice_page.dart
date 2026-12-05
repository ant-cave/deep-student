// voice_page.dart — 语音输入页（降级方案：音频文件导入→转写→复制/追加）
// 上游出处: src/voice-input/{controller.ts, audio.ts, types.ts, config.ts}
// 协议: L18-media-docs.json voice_input_transcribe（见 voice_model.dart 头注释）
// 降级说明：Flutter 端无浏览器 getUserMedia，工程零新依赖（不引入录音包）
// → 不做端上录音；提供音频文件导入（mp3/m4a/wav/ogg/webm/flac）→Base64→转写。
// 转写结果可复制到剪贴板或直接送入对话（若宿主传入 onSendToChat）。
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../protocol.dart';
import 'voice_model.dart';

class VoiceInputPage extends StatefulWidget {
  final DsProtocolClient? client;

  /// 转写结果送入对话（宿主注入回调；未注入则只复制）
  final void Function(String text)? onSendToChat;

  const VoiceInputPage({super.key, this.client, this.onSendToChat});

  @override
  State<VoiceInputPage> createState() => _VoiceInputPageState();
}

class _VoiceInputPageState extends State<VoiceInputPage> {
  bool _transcribing = false;
  String? _error;
  String? _errorCode;
  VoiceTranscribeResponse? _result;
  final List<VoiceHistoryEntry> _history = [];

  Future<void> _pickAndTranscribe() async {
    final c = widget.client;
    if (c == null) {
      setState(() => _error = '未连接 Host');
      return;
    }
    // 移动端简易文件选择：无需 file_picker 依赖，用安全目录约定 +
    // 手动路径输入兜底（桌面调试）或 adb push 到应用目录。这里提供路径输入。
    final path = await showDialog<String>(
      context: context,
      builder: (ctx) {
        final ctl = TextEditingController();
        return AlertDialog(
          title: const Text('导入音频文件'),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            const Text('输入音频文件绝对路径\n（mp3/m4a/wav/ogg/webm/flac）',
                style: TextStyle(fontSize: 12)),
            TextField(controller: ctl, decoration: const InputDecoration(hintText: '/path/to/audio.mp3')),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('取消')),
            FilledButton(onPressed: () => Navigator.pop(ctx, ctl.text.trim()), child: const Text('转写')),
          ],
        );
      },
    );
    if (path == null || path.isEmpty) return;

    setState(() {
      _transcribing = true;
      _error = null;
      _errorCode = null;
      _result = null;
    });
    try {
      final file = File(path);
      final bytes = await file.length() > 0 ? await file.readAsBytes() : <int>[];
      if (bytes.isEmpty) throw '文件不存在或为空：$path';
      final req = buildTranscribeRequest(
        audioBase64: base64Encode(bytes),
        mimeType: inferMimeType(path),
      );
      final res = await c.invoke('voice_input_transcribe', {'request': req});
      if (!mounted) return;
      if (res.ok) {
        final r = VoiceTranscribeResponse.fromJson(res.decoded);
        setState(() {
          _result = r;
          _transcribing = false;
          _history.insert(0, VoiceHistoryEntry.fromResponse(r));
        });
      } else {
        setState(() {
          _transcribing = false;
          _error = res.error ?? '转写失败';
          _errorCode = normalizeVoiceErrorCode(res.error ?? '');
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _transcribing = false;
        _error = '$e';
        _errorCode = normalizeVoiceErrorCode('$e');
      });
    }
  }

  void _useResult() {
    final r = _result;
    if (r == null) return;
    if (widget.onSendToChat != null) {
      widget.onSendToChat!(r.text);
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('已送入对话')));
      }
    } else {
      _copyResult();
    }
  }

  Future<void> _copyResult() async {
    final r = _result;
    if (r == null) return;
    await Clipboard.setData(ClipboardData(text: r.text));
    if (mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('转写文本已复制')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final r = _result;
    return Scaffold(
      appBar: AppBar(
        title: const Text('语音输入'),
        actions: [
          IconButton(onPressed: _pickAndTranscribe, icon: const Icon(Icons.upload_file), tooltip: '导入音频转写'),
        ],
      ),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                const Icon(Icons.mic_none),
                const SizedBox(width: 8),
                Expanded(child: Text('降级方案：文件导入转写', style: Theme.of(context).textTheme.titleSmall)),
              ]),
              const SizedBox(height: 8),
              const Text(
                '上游为桌面级 MediaRecorder 录音（hold-to-talk 热键 + 实时波形）。\n'
                'Flutter 移动端录音需新增 record 依赖（违反零新依赖红线），故降级为：'
                '导入音频文件 → voice_input_transcribe 协议转写 → 复制/送入对话。',
                style: TextStyle(fontSize: 12, color: Colors.grey),
              ),
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: _transcribing ? null : _pickAndTranscribe,
                icon: const Icon(Icons.graphic_eq),
                label: Text(_transcribing ? '转写中…' : '选择音频文件转写'),
              ),
            ]),
          ),
        ),
        if (_errorCode != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text('错误码: $_errorCode\n$_error',
                style: const TextStyle(color: Colors.red, fontSize: 12)),
          )
        else if (_error != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text('$_error', style: const TextStyle(color: Colors.red)),
          ),
        if (r != null) ...[
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('转写结果', style: Theme.of(context).textTheme.titleSmall),
                const SizedBox(height: 8),
                SelectableText(r.text.isEmpty ? '（空文本）' : r.text),
                const SizedBox(height: 8),
                Text(
                  'provider=${r.providerId} model=${r.model}'
                  '${r.language != null ? ' lang=${r.language}' : ''}'
                  '${r.durationMs != null ? ' ${r.durationMs}ms' : ''}',
                  style: const TextStyle(fontSize: 11, color: Colors.grey),
                ),
                const SizedBox(height: 8),
                Wrap(spacing: 8, children: [
                  FilledButton.tonal(onPressed: _copyResult, child: const Text('复制')),
                  FilledButton.tonal(onPressed: _useResult, child: Text(widget.onSendToChat != null ? '送入对话' : '复制')),
                ]),
              ]),
            ),
          ),
        ],
        if (_history.isNotEmpty) ...[
          const SizedBox(height: 16),
          Text('历史', style: Theme.of(context).textTheme.titleSmall),
          ..._history.map((h) => ListTile(
                dense: true,
                leading: const Icon(Icons.history),
                title: Text(historyPreview(h.text), overflow: TextOverflow.ellipsis),
                subtitle: Text('${h.createdAt} · ${h.model ?? ''}',
                    style: const TextStyle(fontSize: 11)),
                onTap: () {
                  setState(() {
                    _result = VoiceTranscribeResponse(
                      text: h.text,
                      language: h.language,
                      durationMs: h.durationMs,
                      providerId: h.providerId ?? '',
                      model: h.model ?? '',
                    );
                  });
                },
              )),
        ],
      ]),
    );
  }
}
