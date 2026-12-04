import 'package:flutter/material.dart';

import '../protocol.dart';
import 'flashcards_model.dart';

/// B4-2: 闪卡页（对齐上游 src/features/flashcards 移动形态）。
///
/// UI_SPEC §导航：闪卡为应用启动器入口（cardsHubTabs）；上游移动端分两屏：
/// - 今日（TodayScreen）：到期统计 + 开始复习入口
/// - 卡库（LibraryScreen）：卡组列表（deck 计数）+ 卡片分页列表
/// 复习会话（ReviewSessionScreen）：翻面 + 四档评分（FSRS 在 Host 侧，
/// 客户端只发 fsrs_rate 命令）。
class FlashcardsPage extends StatefulWidget {
  final DsProtocolClient? client;
  const FlashcardsPage({super.key, this.client});

  @override
  State<FlashcardsPage> createState() => _FlashcardsPageState();
}

class _FlashcardsPageState extends State<FlashcardsPage> {
  // main tabs: today / library（上游 cardsHubTabs 移动端顺序）
  bool _libraryTab = false;

  // Library state
  LibraryListResponse? _lib;
  bool _libLoading = false;
  String? _libError;

  // Review session state
  List<ReviewCard>? _queue;
  int _queueIndex = 0;
  bool _revealed = false;
  bool _sessionLoading = false;
  String? _sessionError;
  int _sessionDone = 0;
  final Stopwatch _answerStopwatch = Stopwatch();

  @override
  void initState() {
    super.initState();
    _loadLibrary();
  }

  Future<void> _loadLibrary() async {
    final client = widget.client;
    if (client == null) return;
    setState(() {
      _libLoading = true;
      _libError = null;
    });
    final res = await client.invoke('list_anki_library_cards', {
      'request': {'page': 1, 'pageSize': 50, 'includeDecks': true},
    });
    if (!mounted) return;
    if (res.ok && res.decoded is Map) {
      setState(() {
        _lib = LibraryListResponse.fromJson(res.decoded as Map);
        _libLoading = false;
      });
    } else {
      setState(() {
        _libError = res.error ?? '卡库加载失败';
        _libLoading = false;
      });
    }
  }

  // ------------------------------------------------------------ review flow

  Future<void> _startReview() async {
    final client = widget.client;
    if (client == null) return;
    setState(() {
      _sessionLoading = true;
      _sessionError = null;
    });
    // fsrs_get_due 直接给到期卡（含新卡入队后的状态）；与上游 TodayScreen
    // 「开始复习」同路径：先取 due，空则尝试从卡库 enqueue 新卡。
    final due = await client.invoke('fsrs_get_due', {'limit': 50});
    if (!mounted) return;
    if (!due.ok) {
      setState(() {
        _sessionError = due.error ?? '获取到期卡失败';
        _sessionLoading = false;
      });
      return;
    }
    final parsed = parseEnqueueResult(due.decoded);
    var cards = parsed.cards;
    if (cards.isEmpty && parsed.error == null) {
      // 无到期卡：把卡库里的卡批量入队（上游 enqueueBatchForReview 语义）。
      final lib = _lib;
      if (lib != null && lib.items.isNotEmpty) {
        final ids = lib.items.take(20).map((c) => c.id).toList();
        final enq = await client.invoke('fsrs_enqueue_cards', {'ankiCardIds': ids});
        if (!mounted) return;
        final ep = parseEnqueueResult(enq.decoded);
        cards = ep.cards;
        if (ep.error != null) {
          setState(() {
            _sessionError = ep.error;
            _sessionLoading = false;
          });
          return;
        }
      }
    } else if (parsed.error != null) {
      setState(() {
        _sessionError = parsed.error;
        _sessionLoading = false;
      });
      return;
    }
    setState(() {
      _queue = cards;
      _queueIndex = 0;
      _revealed = false;
      _sessionDone = 0;
      _sessionLoading = false;
      _libraryTab = false;
    });
    _answerStopwatch.reset();
    _answerStopwatch.start();
  }

  Future<void> _rate(int rating) async {
    final client = widget.client;
    final queue = _queue;
    if (client == null || queue == null || _queueIndex >= queue.length) return;
    final card = queue[_queueIndex];
    _answerStopwatch.stop();
    final res = await client.invoke('fsrs_rate', {
      'cardStateId': card.id,
      'rating': rating,
      'durationMs': _answerStopwatch.elapsedMilliseconds,
      'clientOpId': DateTime.now().microsecondsSinceEpoch.toString(),
    });
    if (!mounted) return;
    final parsed = parseRateResult(res.decoded);
    if (parsed.error != null) {
      setState(() => _sessionError = parsed.error);
      return;
    }
    setState(() {
      _sessionDone++;
      _sessionError = null;
      if (_queueIndex + 1 >= queue.length) {
        _queue = null; // 会话结束
      } else {
        _queueIndex++;
        _revealed = false;
      }
    });
    _answerStopwatch.reset();
    _answerStopwatch.start();
    // 后台刷新卡库统计。
    _loadLibrary();
  }

  // ---------------------------------------------------------------- build

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    if (widget.client == null) {
      return Center(child: Text('未连接 Host', style: TextStyle(color: scheme.onSurfaceVariant)));
    }
    if (_sessionLoading) return const Center(child: CircularProgressIndicator());
    if (_queue != null) return _buildSession(context, scheme);
    return _buildHub(context, scheme);
  }

  Widget _buildHub(BuildContext context, ColorScheme scheme) {
    return Column(children: [
      // 顶部 tab：今日 / 卡库（上游 cardsHubTabs 顺序）。
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        child: SegmentedButton<bool>(
          segments: const [
            ButtonSegment(value: false, icon: Icon(Icons.today_outlined, size: 18), label: Text('今日')),
            ButtonSegment(value: true, icon: Icon(Icons.library_books_outlined, size: 18), label: Text('卡库')),
          ],
          selected: {_libraryTab},
          onSelectionChanged: (s) => setState(() => _libraryTab = s.first),
        ),
      ),
      Divider(height: 1, color: scheme.outlineVariant.withValues(alpha: 0.4)),
      Expanded(
        child: _libraryTab ? _buildLibrary(context, scheme) : _buildToday(context, scheme),
      ),
    ]);
  }

  Widget _buildToday(BuildContext context, ColorScheme scheme) {
    final lib = _lib;
    final due = lib?.decks.fold<int>(0, (a, d) => a + d.due) ?? 0;
    final fresh = lib?.decks.fold<int>(0, (a, d) => a + d.newCount) ?? 0;
    return RefreshIndicator(
      onRefresh: _loadLibrary,
      child: ListView(padding: const EdgeInsets.all(16), children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('今日复习', style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 12),
              Row(children: [
                _stat(context, '到期', due, scheme.primary),
                const SizedBox(width: 24),
                _stat(context, '新卡', fresh, scheme.tertiary),
              ]),
              const SizedBox(height: 16),
              FilledButton.icon(
                icon: const Icon(Icons.play_arrow),
                label: Text(due + fresh > 0 ? '开始复习（${due + fresh} 张）' : '开始复习'),
                onPressed: _startReview,
              ),
            ]),
          ),
        ),
        if (_sessionError != null)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Text(_sessionError!, style: TextStyle(color: scheme.error, fontSize: 13)),
          ),
        if (lib == null && !_libLoading)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Text('卡库尚未加载', style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 13)),
          ),
      ]),
    );
  }

  Widget _stat(BuildContext context, String label, int v, Color color) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text('$v', style: TextStyle(fontSize: 28, fontWeight: FontWeight.w700, color: color)),
      Text(label, style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant)),
    ]);
  }

  Widget _buildLibrary(BuildContext context, ColorScheme scheme) {
    final lib = _lib;
    if (_libLoading) return const Center(child: CircularProgressIndicator());
    if (_libError != null) {
      return Center(child: Text(_libError!, style: TextStyle(color: scheme.error)));
    }
    if (lib == null) return const SizedBox.shrink();
    return RefreshIndicator(
      onRefresh: _loadLibrary,
      child: ListView(padding: const EdgeInsets.symmetric(vertical: 8), children: [
        // 卡组计数条（deck 计数，上游 LibraryScreen deckBuckets）。
        if (lib.decks.isNotEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: lib.decks.map((d) => Chip(
                label: Text(
                  '${d.name.isEmpty ? "未分组" : d.name}（${d.due} 到期 / ${d.all} 张）',
                  style: const TextStyle(fontSize: 12),
                ),
              )).toList(),
            ),
          ),
        const SizedBox(height: 8),
        if (lib.items.isEmpty)
          Center(
            child: Padding(
              padding: const EdgeInsets.all(32),
              child: Text('卡库为空（可在会话中生成闪卡）',
                  style: TextStyle(color: scheme.onSurfaceVariant)),
            ),
          )
        else
          ...lib.items.map((c) => ListTile(
                leading: Icon(
                  c.suspended ? Icons.pause_circle_outline : Icons.style_outlined,
                  size: 22,
                  color: c.suspended
                      ? scheme.onSurfaceVariant
                      : (c.isDue ? scheme.primary : scheme.tertiary),
                ),
                title: Text(c.front, maxLines: 2, overflow: TextOverflow.ellipsis),
                subtitle: Text(
                  [if (c.deckName.isNotEmpty) c.deckName,
                   if (c.isDue) '到期',
                   if (!c.enqueued) '未入队',
                   if (c.suspended) '已暂停']
                      .join(' · '),
                  style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
                ),
                onTap: () => _showCardDetail(context, c),
              )),
      ]),
    );
  }

  void _showCardDetail(BuildContext context, LibraryCard c) {
    showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(c.front, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
            const SizedBox(height: 12),
            Text(c.back, style: TextStyle(fontSize: 14, color: Theme.of(ctx).colorScheme.onSurface)),
            const SizedBox(height: 12),
            Text('卡组: ${c.deckName.isEmpty ? "未分组" : c.deckName} · 状态: ${c.suspended ? "已暂停" : (c.isDue ? "到期" : "未到期")}',
                style: TextStyle(fontSize: 12, color: Theme.of(ctx).colorScheme.onSurfaceVariant)),
          ]),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------- session

  Widget _buildSession(BuildContext context, ColorScheme scheme) {
    final queue = _queue!;
    final card = queue[_queueIndex];
    return Column(children: [
      // 会话顶栏：进度 + 退出。
      Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
        child: Row(children: [
          IconButton(
            icon: const Icon(Icons.close, size: 20),
            tooltip: '结束复习',
            onPressed: () => setState(() => _queue = null),
          ),
          Expanded(
            child: LinearProgressIndicator(
              value: queue.isEmpty ? 0 : (_queueIndex + (card.hasContent ? 0 : 0)) / queue.length,
              minHeight: 4,
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(left: 12),
            child: Text('${_queueIndex + 1} / ${queue.length} · 已完成 $_sessionDone',
                style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant)),
          ),
        ]),
      ),
      if (_sessionError != null)
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Text(_sessionError!, style: TextStyle(color: scheme.error, fontSize: 12)),
        ),
      Expanded(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(children: [
            Expanded(
              child: Center(
                child: SingleChildScrollView(
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    // 正面（题目）。
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(24),
                      decoration: BoxDecoration(
                        color: scheme.surfaceContainerLow,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: scheme.outlineVariant.withValues(alpha: 0.4)),
                      ),
                      child: SelectableText(
                        card.front.isEmpty ? '（空卡面）' : card.front,
                        style: const TextStyle(fontSize: 18, height: 1.5),
                      ),
                    ),
                    // 背面（翻面后显示；上游 ReviewCardSurface 翻面语义）。
                    if (_revealed) ...[
                      const SizedBox(height: 16),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(24),
                        decoration: BoxDecoration(
                          color: scheme.primaryContainer.withValues(alpha: 0.3),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: SelectableText(
                          card.back.isEmpty ? '（空背面）' : card.back,
                          style: TextStyle(fontSize: 16, height: 1.5, color: scheme.onSurface),
                        ),
                      ),
                    ],
                  ]),
                ),
              ),
            ),
            // 翻面按钮 / 四档评分条（RatingBar：重来/困难/良好/简单）。
            if (!_revealed)
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  icon: const Icon(Icons.visibility),
                  label: const Text('显示答案'),
                  onPressed: () => setState(() => _revealed = true),
                ),
              )
            else
              Row(children: [
                for (final (rating, label) in fsrsRatingLabels) ...[
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => _rate(rating),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                      ),
                      child: Text(label, style: const TextStyle(fontSize: 13)),
                    ),
                  ),
                  if (rating != 4) const SizedBox(width: 8),
                ],
              ]),
          ]),
        ),
      ),
    ]);
  }
}
