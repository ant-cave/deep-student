// dashboard_page.dart — 学习桌面（移动端摘要版：今日概览卡片流）
// 上游出处: src/features/learning-today/dashboardWidgets.tsx（概览卡片流）
//   + src/features/study-space/（学习桌面聚合）
// 协议: 见 dashboard_model.dart 头注释（全部复用已有模块协议命令）
import 'package:flutter/material.dart';

import '../../protocol.dart';
import 'dashboard_model.dart';

class DashboardPage extends StatefulWidget {
  final DsProtocolClient? client;
  const DashboardPage({super.key, this.client});

  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  bool _loading = false;
  DashboardSnapshot? _snap;
  String? _fatalError;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<InvokeResult?> _try(String cmd, Object? args) async {
    final c = widget.client;
    if (c == null) return null;
    try {
      return await c.invoke(cmd, args);
    } catch (e) {
      return InvokeResult.failure('$e');
    }
  }

  Future<void> _load() async {
    if (widget.client == null) {
      setState(() => _fatalError = '未连接 Host');
      return;
    }
    setState(() {
      _loading = true;
      _fatalError = null;
    });
    final today = isoDate(DateTime.now());

    // 五路并行拉取，局部失败不阻塞（对齐上游 dashboardWidgets 卡片流语义）
    final results = await Future.wait([
      _try('study_time_range', {'from': today, 'to': today}),
      _try('pomodoro_daily_stats', {'days': 1}),
      _try('review_plan_get_due', {'examId': null, 'untilDate': null}),
      _try('insight_list', {'status': 'active', 'limit': 100}),
      _try('chat_v2_list_sessions', {'limit': 20}),
    ]);

    if (!mounted) return;
    final studyRes = results[0];
    final pomoRes = results[1];
    final reviewRes = results[2];
    final insightRes = results[3];
    final sessionRes = results[4];

    final snap = DashboardSnapshot(
      studyCard: studyRes == null
          ? failCard('study', '今日学习', '未连接 Host')
          : studyRes.ok
              ? parseStudyCard(studyRes.decoded, today)
              : failCard('study', '今日学习', studyRes.error ?? ''),
      pomodoroCard: pomoRes == null
          ? failCard('pomodoro', '番茄钟', '未连接 Host')
          : pomoRes.ok
              ? parsePomodoroCard(pomoRes.decoded, today)
              : failCard('pomodoro', '番茄钟', pomoRes.error ?? ''),
      reviewCard: reviewRes == null
          ? failCard('review', '待复习', '未连接 Host')
          : reviewRes.ok
              ? parseReviewCard(reviewRes.decoded)
              : failCard('review', '待复习', reviewRes.error ?? ''),
      insightCard: insightRes == null
          ? failCard('insight', '活跃洞察', '未连接 Host')
          : insightRes.ok
              ? parseInsightCard(insightRes.decoded)
              : failCard('insight', '活跃洞察', insightRes.error ?? ''),
      sessionCard: sessionRes == null
          ? failCard('sessions', '最近会话', '未连接 Host')
          : sessionRes.ok
              ? parseSessionCard(sessionRes.decoded)
              : failCard('sessions', '最近会话', sessionRes.error ?? ''),
    );

    setState(() {
      _snap = snap;
      _loading = false;
      _fatalError = snap.okCount == 0 ? '全部数据源失败，检查 Host 连接' : null;
    });
  }

  String _cardValue(DashCard c) {
    switch (c.id) {
      case 'study':
        return (c.data['formatted'] ?? '0 分钟') as String;
      case 'pomodoro':
        final n = c.data['completed'] ?? 0;
        final m = c.data['minutes'] ?? 0;
        return '$n 个番茄 · $m 分钟';
      case 'review':
        return '${c.data['dueCount'] ?? 0} 条到期';
      case 'insight':
        return '${c.data['count'] ?? 0} 条活跃';
      case 'sessions':
        return '${c.data['count'] ?? 0} 个会话';
      default:
        return '';
    }
  }

  IconData _cardIcon(String id) => switch (id) {
        'study' => Icons.menu_book,
        'pomodoro' => Icons.timer,
        'review' => Icons.fact_check,
        'insight' => Icons.lightbulb,
        'sessions' => Icons.forum,
        _ => Icons.widgets,
      };

  @override
  Widget build(BuildContext context) {
    final snap = _snap;
    return Scaffold(
      appBar: AppBar(
        title: const Text('学习桌面'),
        actions: [IconButton(onPressed: _load, icon: const Icon(Icons.refresh))],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _fatalError != null
              ? Center(
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Text('⚠ $_fatalError', style: const TextStyle(color: Colors.red)),
                  const SizedBox(height: 8),
                  FilledButton.tonal(onPressed: _load, child: const Text('重试')),
                ]))
              : snap == null
                  ? const SizedBox.shrink()
                  : RefreshIndicator(
                      onRefresh: _load,
                      child: ListView(
                        padding: const EdgeInsets.all(12),
                        children: [
                          Text('今日概览 · ${isoDate(DateTime.now())}',
                              style: Theme.of(context).textTheme.titleMedium),
                          const SizedBox(height: 8),
                          ...snap.cards.map((c) => Card(
                                margin: const EdgeInsets.symmetric(vertical: 4),
                                child: ListTile(
                                  leading: Icon(_cardIcon(c.id),
                                      color: c.ok ? null : Colors.grey),
                                  title: Text(c.title),
                                  subtitle: c.ok
                                      ? Text(_cardValue(c))
                                      : Text('失败: ${c.error ?? '未知'}',
                                          style: const TextStyle(
                                              color: Colors.red, fontSize: 12)),
                                  trailing: Text(
                                      '${DateTime.now().hour}:${DateTime.now().minute.toString().padLeft(2, '0')}',
                                      style: const TextStyle(
                                          fontSize: 10, color: Colors.grey)),
                                ),
                              )),
                          const SizedBox(height: 8),
                          Text(
                            '聚合 ${snap.cards.length} 路数据源，成功 ${snap.okCount} 路'
                            '${snap.failCount > 0 ? '，失败 ${snap.failCount} 路（局部失败不阻塞）' : ''}',
                            style: Theme.of(context)
                                .textTheme
                                .bodySmall!
                                .copyWith(color: Colors.grey),
                          ),
                        ],
                      ),
                    ),
    );
  }
}
