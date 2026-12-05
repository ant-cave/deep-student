// pomodoro_page.dart — 番茄钟页（计时器 / 今日统计 / 趋势与 streak）
// UI 结构对齐上游 PomodoroPanel.tsx + PomodoroStatsPopover.tsx 的移动形态。
import 'dart:async';

import 'package:flutter/material.dart';

import '../../protocol.dart';
import 'pomodoro_model.dart';

enum PomoTab { timer, today, trend }

class PomodoroPage extends StatefulWidget {
  final DsProtocolClient? client;
  const PomodoroPage({super.key, this.client});

  @override
  State<PomodoroPage> createState() => _PomodoroPageState();
}

class _PomodoroPageState extends State<PomodoroPage> {
  PomoTab _tab = PomoTab.timer;
  final PomodoroEngine _engine = PomodoroEngine();
  Timer? _ticker;
  String? _error;
  PomoTodayStats? _today;
  List<PomoDailyStat> _daily = const [];
  PomoStreakStats? _streak;
  bool _alarmSupported = true; // mobile_set_pomodoro_alarm 是否可用
  String _alarmNote = '';

  @override
  void initState() {
    super.initState();
    _engine.startWork();
    _engine.pause();
    _engine.mode = PomoMode.idle;
    _engine.timeLeft = _engine.settings.workDuration;
    _loadStats();
    _startTicker();
  }

  @override
  void dispose() {
    _ticker?.cancel();
    // 离开页面取消后台闹钟（对齐上游：idle → deadline 0）
    _syncAlarm();
    super.dispose();
  }

  void _startTicker() {
    _ticker?.cancel();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
  }

  Future<void> _tick() async {
    if (!_engine.isRunning) return;
    final record = _engine.tick();
    if (record != null) {
      await _saveRecord(record);
      await _syncAlarm();
      await _loadStats();
    }
    _syncAlarm();
    if (mounted) setState(() {});
  }

  DsProtocolClient? get _client => widget.client;

  Future<void> _loadStats() async {
    final client = _client;
    if (client == null) return;
    try {
      final t = await client.invoke('pomodoro_today_stats', {});
      if (t.ok && t.decoded != null) {
        if (!mounted) return;
        setState(() => _today = PomoTodayStats.fromJson(t.decoded));
        _engine.completedToday = _today!.completedCount;
      }
      final ov = await client.invoke('pomodoro_stats_overview', {});
      if (ov.ok && ov.decoded is Map) {
        final o = PomoStatsOverview.fromJson(ov.decoded);
        if (!mounted) return;
        setState(() {
          _streak = o.streak;
          _daily = o.daily;
        });
      } else {
        final d = await client.invoke('pomodoro_daily_stats', {'days': 7});
        if (d.ok && d.decoded is List && mounted) {
          setState(() => _daily =
              (d.decoded as List).map((e) => PomoDailyStat.fromJson(e)).toList());
        }
      }
    } catch (e) {
      if (mounted) setState(() => _error = '统计加载失败: $e');
    }
  }

  Future<void> _saveRecord(Map<String, Object?> input) async {
    final client = _client;
    if (client == null) return;
    // 真实 ISO 开始时间由引擎阶段进入时刻近似（此处用 now-实际时长）
    final actual = (input['actualDuration'] ?? 0) as int;
    input['startTime'] =
        DateTime.now().subtract(Duration(seconds: actual)).toIso8601String();
    input['endTime'] = DateTime.now().toIso8601String();
    try {
      await client.invoke('pomodoro_create_record', {'input': input});
    } catch (e) {
      if (mounted) setState(() => _error = '记录落库失败: $e');
    }
  }

  /// 对齐上游 androidBackgroundAlarm.ts：running 且开启后台完成时设 deadline，
  /// 否则取消。mobile_set_pomodoro_alarm 为 shellNative 命令，Host 网关可能不支持 → 降级。
  Future<void> _syncAlarm() async {
    final client = _client;
    if (client == null || !_alarmSupported) return;
    final deadline = _engine.currentAlarmDeadline();
    final isWork = _engine.mode == PomoMode.work;
    try {
      await client.invoke(
          'mobile_set_pomodoro_alarm',
          setPomodoroAlarmArgs(
            deadline: deadline,
            title: isWork ? '专注完成' : '休息结束',
            body: isWork ? '番茄钟：专注阶段结束，休息一下吧' : '番茄钟：休息结束，继续专注',
          ));
      _alarmSupported = true;
    } catch (_) {
      // WebUI Host 网关无 shellNative 命令 → 前台 Timer 降级（_ticker 已兜底阶段切换提示）
      _alarmSupported = false;
      _alarmNote = '后台完成提醒不可用（需 Android 壳），已降级为前台提示';
    }
  }

  void _start() {
    setState(() {
      if (_engine.mode == PomoMode.idle) {
        _engine.startWork();
      } else {
        _engine.resume();
      }
    });
    _syncAlarm();
  }

  void _pause() {
    setState(_engine.pause);
    _syncAlarm();
  }

  Future<void> _finishEarly() async {
    final rec = _engine.completeWorkEarly();
    setState(() {});
    if (rec != null) {
      await _saveRecord(rec);
      await _loadStats();
    }
    _syncAlarm();
  }

  Future<void> _interrupt() async {
    final rec = _engine.interruptWork();
    setState(() {});
    if (rec != null) {
      await _saveRecord(rec);
      await _loadStats();
    }
    _syncAlarm();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('番茄钟')),
      body: Column(
        children: [
          if (_error != null)
            Padding(
                padding: const EdgeInsets.all(6),
                child: Text(_error!,
                    style: TextStyle(color: colors.error, fontSize: 12))),
          SegmentedButton<PomoTab>(
            segments: const [
              ButtonSegment(value: PomoTab.timer, label: Text('计时')),
              ButtonSegment(value: PomoTab.today, label: Text('今日')),
              ButtonSegment(value: PomoTab.trend, label: Text('趋势')),
            ],
            selected: {_tab},
            onSelectionChanged: (s) => setState(() => _tab = s.first),
          ),
          Expanded(
            child: switch (_tab) {
              PomoTab.timer => _buildTimer(colors),
              PomoTab.today => _buildToday(colors),
              PomoTab.trend => _buildTrend(colors),
            },
          ),
        ],
      ),
    );
  }

  Widget _buildTimer(ColorScheme colors) {
    final total = _engine.isCountUp
        ? 0
        : (_engine.mode == PomoMode.work
            ? _engine.settings.workDuration
            : _engine.mode == PomoMode.shortBreak
                ? _engine.settings.shortBreak
                : _engine.settings.longBreak);
    final progress =
        total > 0 ? 1.0 - _engine.timeLeft / total : 0.0;
    final modeLabel = switch (_engine.mode) {
      PomoMode.work => '专注',
      PomoMode.shortBreak => '短休息',
      PomoMode.longBreak => '长休息',
      PomoMode.idle => '待命',
    };
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(modeLabel, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 12),
          SizedBox(
            width: 220,
            height: 220,
            child: Stack(
              alignment: Alignment.center,
              children: [
                CircularProgressIndicator(
                  value: _engine.isCountUp ? null : progress,
                  strokeWidth: 10,
                ),
                Text(
                  _engine.isCountUp
                      ? '+${fmtDuration(_engine.timeLeft)}'
                      : fmtDuration(_engine.timeLeft),
                  style: Theme.of(context).textTheme.headlineMedium,
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          Wrap(spacing: 10, children: [
            if (!_engine.isRunning)
              FilledButton.icon(
                  onPressed: _start,
                  icon: const Icon(Icons.play_arrow),
                  label: const Text('开始')),
            if (_engine.isRunning && !_engine.settings.strictMode)
              OutlinedButton.icon(
                  onPressed: _pause,
                  icon: const Icon(Icons.pause),
                  label: const Text('暂停')),
            if (_engine.mode == PomoMode.work && _engine.isRunning) ...[
              OutlinedButton(
                  onPressed: _engine.settings.strictMode ? null : _finishEarly,
                  child: const Text('提前完成')),
              OutlinedButton(
                  onPressed: _engine.settings.strictMode ? null : _interrupt,
                  child: const Text('中断')),
            ],
          ]),
          const SizedBox(height: 12),
          Text('今日完成 ${_engine.completedToday} / 目标 ${_engine.settings.dailyGoal}'),
          if (_alarmNote.isNotEmpty)
            Padding(
              padding: const EdgeInsets.all(6),
              child: Text(_alarmNote,
                  style: TextStyle(color: colors.outline, fontSize: 11)),
            ),
          if (!_alarmSupported) Text(_alarmNote, style: const TextStyle(fontSize: 11)),
        ],
      ),
    );
  }

  Widget _buildToday(ColorScheme colors) {
    final t = _today;
    if (t == null) return const Center(child: Text('加载中…'));
    return ListView(padding: const EdgeInsets.all(16), children: [
      _statCard('完成番茄', '${t.completedCount}'),
      _statCard('总专注', fmtDuration(t.totalFocusSeconds)),
      _statCard('有效专注', fmtDuration(t.completedFocusSeconds)),
      _statCard('被打断', '${t.interruptedCount} 次'),
      if (_streak != null)
        _statCard('连续达成',
            '${_streak!.currentStreakDays} 天（最长 ${_streak!.longestStreakDays}）'),
    ]);
  }

  Widget _buildTrend(ColorScheme colors) {
    if (_daily.isEmpty) return const Center(child: Text('暂无数据'));
    final maxSec = _daily
        .map((d) => d.focusSeconds)
        .fold(1, (a, b) => a > b ? a : b);
    return ListView(
      padding: const EdgeInsets.all(16),
      children: _daily.map((d) {
        final frac = d.focusSeconds / maxSec;
        return ListTile(
          title: Text(d.date.isEmpty ? '(无效日期)' : d.date),
          subtitle: LinearProgressIndicator(value: frac),
          trailing: Text('${fmtDuration(d.focusSeconds)}\n${d.completedCount}🍅',
              textAlign: TextAlign.end, style: const TextStyle(fontSize: 11)),
        );
      }).toList(),
    );
  }

  Widget _statCard(String label, String value) => Card(
        child: ListTile(title: Text(label), trailing: Text(value)),
      );
}
