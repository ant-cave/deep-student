// learning_today_page.dart — 今日学习页（三线汇总 / 到期错题复习 / 时长对账）
// UI 对齐上游 TodayReviewHint.tsx + TodayStudySummaryCard.tsx + DueMistakesReviewOverlay.tsx 的移动形态。
import 'package:flutter/material.dart';

import '../../protocol.dart';
import '../pomodoro/pomodoro_model.dart' show PomoDailyStat;
import 'learning_today_model.dart';

class LearningTodayPage extends StatefulWidget {
  final DsProtocolClient? client;
  const LearningTodayPage({super.key, this.client});

  @override
  State<LearningTodayPage> createState() => _LearningTodayPageState();
}

class _LearningTodayPageState extends State<LearningTodayPage> {
  bool _loading = false;
  String? _error;
  TodayLearning? _today;
  List<DueMistakeItem> _dueItems = [];
  int _missing = 0;
  ReconciledStudyWindow? _reconciled;

  DsProtocolClient? get _client => widget.client;

  @override
  void initState() {
    super.initState();
    _loadToday();
    _loadReconciliation();
  }

  Future<void> _loadToday() async {
    final client = _client;
    if (client == null) {
      setState(() => _error = '未连接 Host');
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final cards = await client.invoke('fsrs_get_stats', {});
      final plans = await client.invoke('review_plan_get_stats', {'examId': null});
      // 到期笔记：遍历笔记学习属性（本批不引入 dstu 全量遍历，先用 vfs 子命令占位读 failed 时清零）
      int notesDue = 0;
      final List<DueNote> dueNotes = [];
      final t = TodayLearning(
        cards: cards.ok && cards.decoded is Map
            ? FsrsStats.fromJson(cards.decoded).due
            : 0,
        mistakes: plans.ok && plans.decoded is Map
            ? ReviewPlanStats.fromJson(plans.decoded).dueToday
            : 0,
        notes: notesDue,
        dueNotes: dueNotes,
        cardsTotal: cards.ok && cards.decoded is Map
            ? FsrsStats.fromJson(cards.decoded).total
            : null,
        plansTotal: plans.ok && plans.decoded is Map
            ? ReviewPlanStats.fromJson(plans.decoded).totalPlans
            : null,
      );
      if (!mounted) return;
      setState(() => _today = t);
    } catch (e) {
      if (mounted) setState(() => _error = '加载失败: $e');
    }
    if (mounted) setState(() => _loading = false);
  }

  /// 学习时长对账：study_time_range + pomodoro_daily_stats + fsrs_get_review_statistics
  Future<void> _loadReconciliation() async {
    final client = _client;
    if (client == null) return;
    final now = DateTime.now();
    final endKey =
        '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    final start = now.subtract(const Duration(days: 6));
    final startKey =
        '${start.year}-${start.month.toString().padLeft(2, '0')}-${start.day.toString().padLeft(2, '0')}';
    try {
      final st = await client.invoke('study_time_range', {'from': startKey, 'to': endKey});
      final studyDays = st.ok && st.decoded is List
          ? (st.decoded as List).map((e) => StudyTimeDay.fromJson(e)).toList()
          : <StudyTimeDay>[];
      final po = await client.invoke('pomodoro_daily_stats', {'days': 7});
      final pomoDays = po.ok && po.decoded is List
          ? (po.decoded as List)
              .map((e) {
                final d = PomoDailyStat.fromJson(e);
                return PomoDailyLite(
                    date: d.date,
                    focusSeconds: d.focusSeconds,
                    completedCount: d.completedCount);
              })
              .toList()
          : <PomoDailyLite>[];
      final fr = await client.invoke('fsrs_get_review_statistics', {'days': 7});
      final fsrsDays = fr.ok &&
              fr.decoded is Map &&
              (fr.decoded as Map)['dailyReviews'] is List
          ? ((fr.decoded as Map)['dailyReviews'] as List)
              .map((e) => FsrsDailyReview.fromJson(e))
              .toList()
          : <FsrsDailyReview>[];
      if (!mounted) return;
      setState(() {
        _reconciled = reconcileStudyWindow(ReconcileStudyWindowInput(
          startKey: startKey,
          endKey: endKey,
          maxDays: 7,
          studyTimeDaily: studyDays,
          pomodoroDaily: pomoDays,
          fsrsDailyReviews: fsrsDays,
        ));
      });
    } catch (_) {
      // 对账失败静默：卡片显示占位
    }
  }

  /// 到期错题复习（上游 loadDueMistakeItems：review_plan_get_due + qbank_get_question 批量）
  Future<void> _openDueMistakes() async {
    final client = _client;
    if (client == null) return;
    setState(() => _loading = true);
    try {
      final due = await client
          .invoke('review_plan_get_due', {'examId': null, 'untilDate': null});
      final plans = due.ok && due.decoded is Map
          ? ((due.decoded as Map)['plans'] as List? ?? [])
              .map((e) => ReviewPlanItem.fromJson(e))
              .toList()
          : <ReviewPlanItem>[];
      final items = <DueMistakeItem>[];
      var missing = 0;
      for (final p in plans) {
        final q = await client.invoke('qbank_get_question', {'questionId': p.questionId});
        if (q.ok && q.decoded is Map) {
          items.add(DueMistakeItem(plan: p, question: (q.decoded as Map).cast<String, Object?>()));
        } else {
          missing++;
        }
      }
      if (!mounted) return;
      setState(() {
        _dueItems = items;
        _missing = missing;
        _loading = false;
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = '到期错题加载失败: $e';
          _loading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('今日学习')),
      body: RefreshIndicator(
        onRefresh: () async {
          await _loadToday();
          await _loadReconciliation();
        },
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(_error!, style: const TextStyle(color: Colors.red, fontSize: 12)),
              ),
            _summaryCard(context),
            const SizedBox(height: 12),
            _reconciledCard(context),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: _loading ? null : _openDueMistakes,
              icon: const Icon(Icons.playlist_add_check),
              label: Text('开始错题复习${_today != null ? '（${_today!.mistakes}）' : ''}'),
            ),
            const SizedBox(height: 12),
            if (_missing > 0)
              Text('$_missing 条计划对应的题目已删除，已跳过',
                  style: const TextStyle(fontSize: 12, color: Colors.grey)),
            ..._dueItems.map(_mistakeTile),
          ],
        ),
      ),
    );
  }

  Widget _summaryCard(BuildContext context) {
    final t = _today;
    if (_loading && t == null) return const Center(child: CircularProgressIndicator());
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('今日待复习', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 12),
          Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [
            _counter(context, '错题', t?.mistakes ?? 0),
            _counter(context, '卡片', t?.cards ?? 0),
            _counter(context, '笔记', t?.notes ?? 0),
          ]),
        ]),
      ),
    );
  }

  Widget _counter(BuildContext context, String label, int n) => Column(children: [
        Text('$n', style: Theme.of(context).textTheme.headlineMedium),
        Text(label, style: Theme.of(context).textTheme.bodySmall),
      ]);

  Widget _reconciledCard(BuildContext context) {
    final r = _reconciled;
    final String main;
    switch (r?.displayMode ?? StudyDisplayMode.empty) {
      case StudyDisplayMode.duration:
        main = fmtStudySeconds(r!.studySeconds);
        break;
      case StudyDisplayMode.activity:
        main = '${r!.totalActivities} 次学习活动';
        break;
      case StudyDisplayMode.seconds:
        main = '${r!.studySeconds} 秒';
        break;
      case StudyDisplayMode.empty:
        main = '0 分钟';
        break;
    }
    return Card(
      child: ListTile(
        title: const Text('近 7 天学习'),
        subtitle: const Text('时长口径：在场/番茄/闪卡计时取单日最大值，不双算'),
        trailing: Text('$main\n活跃 ${r?.activeDays ?? 0} 天',
            textAlign: TextAlign.end, style: const TextStyle(fontSize: 12)),
      ),
    );
  }

  Widget _mistakeTile(DueMistakeItem item) => Card(
        child: ListTile(
          title: Text(item.questionContent,
              maxLines: 3, overflow: TextOverflow.ellipsis),
          subtitle: Text(
              '难度${item.plan.isDifficult ? '高' : '普通'} · 连错${item.plan.consecutiveFailures} · 下次 ${item.plan.nextReviewDate}'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () {},
        ),
      );
}
