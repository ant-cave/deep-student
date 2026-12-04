import 'dart:io';

import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

import 'protocol_stream.dart';

/// B4-1: 音视频播放器（video_player 接 filestream HTTP 流式 URL）。
///
/// 交互对齐上游 MediaStudio 移动播放器形态：
/// - 播放/暂停按钮居中，进度条可拖动跳转（Slider + seekTo）
/// - 时间显示 `当前 / 总时长`；进度条左右两端
/// - 加载/错误态；音频显示封面占位图标
class MediaStreamPlayer extends StatefulWidget {
  final String httpBase;
  final String filePath;
  final bool isAudio;
  final String? title;

  const MediaStreamPlayer({
    super.key,
    required this.httpBase,
    required this.filePath,
    required this.isAudio,
    this.title,
  });

  @override
  State<MediaStreamPlayer> createState() => _MediaStreamPlayerState();
}

class _MediaStreamPlayerState extends State<MediaStreamPlayer> {
  VideoPlayerController? _vc;
  String? _error;
  bool _loading = true;
  bool _dragging = false;
  double _dragValue = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant MediaStreamPlayer old) {
    super.didUpdateWidget(old);
    if (old.filePath != widget.filePath) _reload();
  }

  Future<void> _load() async {
    _disposePlayer();
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      // HEAD 探测确认流可达（filestream 404/403 时给出明确错误）。
      final url = buildStreamUrl(widget.httpBase, 'filestream', widget.filePath);
      final hc = HttpClient()..connectionTimeout = const Duration(seconds: 15);
      final head = await hc.headUrl(Uri.parse(url));
      final hresp = await head.close();
      if (hresp.statusCode != 200) {
        throw HttpException('filestream HTTP ${hresp.statusCode}');
      }
      final vc = VideoPlayerController.networkUrl(
        Uri.parse(url),
        httpHeaders: {'Mime-Type': mimeFromPath(widget.filePath)},
      );
      await vc.initialize();
      if (!mounted) {
        await vc.dispose();
        return;
      }
      setState(() {
        _vc = vc;
        _loading = false;
      });
      vc.addListener(_onTick);
      await vc.play();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = '${widget.isAudio ? '音频' : '视频'}加载失败：$e';
        _loading = false;
      });
    }
  }

  void _reload() => _load();

  void _onTick() {
    if (mounted && _vc?.value.isPlaying != null) setState(() {});
  }

  void _disposePlayer() {
    final vc = _vc;
    _vc = null;
    vc?.removeListener(_onTick);
    vc?.dispose();
  }

  @override
  void dispose() {
    _disposePlayer();
    super.dispose();
  }

  String _fmt(Duration d) {
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    final h = d.inHours;
    return h > 0 ? '$h:$m:$s' : '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null) {
      return Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(widget.isAudio ? Icons.headphones : Icons.movie,
              size: 44, color: scheme.onSurfaceVariant),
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
    final vc = _vc!;
    final v = vc.value;
    final pos = v.position;
    final dur = v.duration;
    final progress = _dragging
        ? _dragValue
        : (dur.inMilliseconds > 0
            ? pos.inMilliseconds / dur.inMilliseconds
            : 0.0);

    final media = widget.isAudio
        ? Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(
              v.isPlaying ? Icons.headphones : Icons.headphones_outlined,
              size: 72,
              color: scheme.primary,
            ),
            if (widget.title != null) ...[
              const SizedBox(height: 12),
              Text(widget.title!,
                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                  textAlign: TextAlign.center),
            ],
          ])
        : AspectRatio(
            aspectRatio: v.aspectRatio > 0 ? v.aspectRatio : 16 / 9,
            child: VideoPlayer(vc),
          );

    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        media,
        const SizedBox(height: 20),
        // 进度条行：当前时间 - slider - 总时长（上游播放器布局）。
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(children: [
            Text(_fmt(pos), style: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant)),
            Expanded(
              child: Slider(
                value: progress.clamp(0.0, 1.0),
                onChangeStart: (val) {
                  setState(() {
                    _dragging = true;
                    _dragValue = val;
                  });
                },
                onChanged: (val) => setState(() {
                  _dragValue = val;
                }),
                onChangeEnd: (val) async {
                  await vc.seekTo(dur * val);
                  if (mounted) {
                    setState(() {
                      _dragging = false;
                    });
                  }
                },
              ),
            ),
            Text(_fmt(dur), style: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant)),
          ]),
        ),
        // 播放/暂停 + 快进快退（±10s，上游 MediaStudio 控制条）。
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          IconButton(
            icon: const Icon(Icons.replay_10),
            tooltip: '后退 10 秒',
            onPressed: () async {
              final t = pos - const Duration(seconds: 10);
              await vc.seekTo(t < Duration.zero ? Duration.zero : t);
            },
          ),
          const SizedBox(width: 12),
          IconButton.filled(
            iconSize: 36,
            icon: Icon(v.isPlaying ? Icons.pause : Icons.play_arrow),
            tooltip: v.isPlaying ? '暂停' : '播放',
            onPressed: () {
              v.isPlaying ? vc.pause() : vc.play();
              setState(() {});
            },
          ),
          const SizedBox(width: 12),
          IconButton(
            icon: const Icon(Icons.forward_10),
            tooltip: '前进 10 秒',
            onPressed: () async {
              final t = pos + const Duration(seconds: 10);
              await vc.seekTo(t > dur ? dur : t);
            },
          ),
        ]),
      ],
    );
  }
}
