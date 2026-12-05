// insights_page.dart — 学习统计看板（时长/频次/掌握度，全部来自协议数据）
import 'package:flutter/material.dart';

import '../../protocol.dart';
import 'insights_model.dart';

class InsightsPage extends StatefulWidget {
  final DsProtocolClient? client;
  const InsightsPage({super.key, this.client});

  @override
  State<InsightsPage> createState() => _InsightsPageState();
}

class _InsightsPageState extends State<InsightsPage> {
  bool _loading = false;
  String? _error;
  InsightsSnapshot? _snap;

  @override
  void initState() {
    super.initState();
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
    final now = DateTime.now();
    final year = now.year;
    final month = now.month;
    final from = isoDate(DateTime(year, 1, 1));
    final to = isoDate(now);

    // 并行拉取五路协议数据（局部失败不阻塞整体）
    final studyRes = await client
        .invoke('study_time_range', {'from': from, 'to': to});
    final heatRes = await client.invoke('qbank_get_activity_heatmap',
        {'request': {'year': year, 'exam_id': null}});
    final trendRes = await client.invoke('qbank_get_learning_trend',
        {'request': {'start_date': from, 'end_date': to, 'exam_id': null}});
    final masteryRes = await client.invoke('mastery_get_overview', {'limit': 20});
    final checkRes = await client.invoke('qbank_get_check_in_calendar',
        {'request': {'year': year, 'month': month, 'exam_id': null}});

    if (!mounted) return;
    final snap = InsightsSnapshot(
      studyDays: studyRes.ok ? parseStudyTimeRange(studyRes.decoded) : const [],
      heatmap: heatRes.ok ? parseHeatmap(heatRes.decoded) : const [],
      trend: trendRes.ok ? parseTrend(trendRes.decoded) : const [],
      mastery: masteryRes.ok ? parseMastery(masteryRes.decoded) : null,
      checkIn: checkRes.ok ? parseCheckIn(checkRes.decoded) : null,
    );
    setState(() {
      _snap = snap;
      _loading = false;
      _error = (studyRes.ok || heatRes.ok || trendRes.ok)
          ? null
          : (studyRes.error ?? heatRes.error ?? '数据加载失败');
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('学习洞察'),
        actions: [
          IconButton(onPressed: _load, icon: const Icon(Icons.refresh)),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _snap == null
              ? Center(child: Text(_error ?? '暂无数据'))
              : ListView(padding: const EdgeInsets.all(12), children: [
                  if (_error != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Text(_error!,
                          style: const TextStyle(color: Colors.red)),
                    ),
                  _overviewCards(),
                  _sectionTitle('学习时长（近30天）'),
                  _studyTimeChart(),
                  _sectionTitle('练习频次（近90天热力条）'),
                  _activityBars(),
                  _sectionTitle('答题趋势（正确率）'),
                  _trendList(),
                  _sectionTitle('掌握度'),
                  _masteryPanel(),
                  _sectionTitle('本月打卡'),
                  _checkInPanel(),
                ]),
    );
  }

  Widget _sectionTitle(String t) => Padding(
        padding: const EdgeInsets.only(top: 16, bottom: 8),
        child: Text(t, style: Theme.of(context).textTheme.titleSmall),
      );

  Widget _overviewCards() {
    final s = _snap!;
    return Row(children: [
      _card('累计时长', _fmtDuration(s.totalStudySeconds)),
      _card('活跃天数', '${s.activeDays}'),
      _card('答题数', '${s.totalAttempts}'),
      _card('正确率', s.totalAttempts == 0
          ? '-'
          : '${(s.totalCorrect / s.totalAttempts * 100).toStringAsFixed(0)}%'),
    ]);
  }

  Widget _card(String label, String value) => Expanded(
        child: Card(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Column(children: [
              Text(value, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              const SizedBox(height: 4),
              Text(label, style: const TextStyle(fontSize: 11)),
            ]),
          ),
        ),
      );

  String _fmtDuration(int seconds) {
    if (seconds < 60) return '${seconds}s';
    if (seconds < 3600) return '${(seconds / 60).toStringAsFixed(0)}m';
    return '${(seconds / 3600).toStringAsFixed(1)}h';
  }

  Widget _studyTimeChart() {
    final days = _snap!.studyDays.where((d) => d.seconds > 0).toList()
      ..sort((a, b) => a.date.compareTo(b.date));
    final recent = days.length > 30 ? days.sublist(days.length - 30) : days;
    if (recent.isEmpty) return const Text('暂无时长记录');
    final maxS = recent.map((d) => d.seconds).reduce((a, b) => a > b ? a : b);
    return SizedBox(
      height: 100,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: recent
            .map((d) => Expanded(
                  child: Tooltip(
                    message: '${d.date}: ${_fmtDuration(d.seconds)}',
                    child: Container(
                      margin: const EdgeInsets.symmetric(horizontal: 1),
                      height: 20 + 80 * d.seconds / maxS,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                  ),
                ))
            .toList(),
      ),
    );
  }

  Widget _activityBars() {
    final pts = _snap!.heatmap.where((p) => p.count > 0).toList()
      ..sort((a, b) => a.date.compareTo(b.date));
    final recent = pts.length > 90 ? pts.sublist(pts.length - 90) : pts;
    if (recent.isEmpty) return const Text('暂无练习记录');
    final maxC = recent.map((p) => p.count).reduce((a, b) => a > b ? a : b);
    return SizedBox(
      height: 70,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: recent
            .map((p) => Expanded(
                  child: Tooltip(
                    message: '${p.date}: ${p.count}题',
                    child: Container(
                      margin: const EdgeInsets.symmetric(horizontal: 0.5),
                      height: 8 + 62 * p.count / maxC,
                      color: Theme.of(context).colorScheme.secondary,
                    ),
                  ),
                ))
            .toList(),
      ),
    );
  }

  Widget _trendList() {
    final pts = _snap!.trend.where((p) => p.attemptCount > 0).toList()
      ..sort((a, b) => b.date.compareTo(a.date));
    if (pts.isEmpty) return const Text('暂无答题记录');
    return Column(
      children: pts.take(10).map((p) => ListTile(
            dense: true,
            title: Text(p.date),
            subtitle: LinearProgressIndicator(value: p.correctRate),
            trailing: Text('${p.attemptCount}题 ${(p.correctRate * 100).toStringAsFixed(0)}%'),
          )).toList(),
    );
  }

  Widget _masteryPanel() {
    final m = _snap!.mastery;
    if (m == null) return const Text('掌握度数据不可用');
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text('概念 ${m.conceptCount} · 薄弱 ${m.weakCount} · 平均分 ${m.avgScore.toStringAsFixed(1)}'),
      ...m.weakest.take(5).map((w) => ListTile(
            dense: true,
            leading: const Icon(Icons.trending_down, color: Colors.orange),
            title: Text(w.conceptKey),
            subtitle: LinearProgressIndicator(value: w.score.clamp(0, 1)),
            trailing: Text('得分 ${(w.score * 100).toStringAsFixed(0)}'),
          )),
    ]);
  }

  Widget _checkInPanel() {
    final c = _snap!.checkIn;
    if (c == null) return const Text('打卡数据不可用');
    return Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [
      _card('连续打卡', '${c.streakDays}天'),
      _card('本月打卡', '${c.monthCheckInDays}天'),
      _card('本月刷题', '${c.monthTotalQuestions}'),
    ]);
  }
}
