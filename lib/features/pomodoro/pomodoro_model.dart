// pomodoro_model.dart — 番茄钟数据模型 + 协议解析
// 协议出处（上游只读精读）:
// - contracts/ipc/L13-vfs-api.json: pomodoro_create_record / pomodoro_get_record /
//   pomodoro_list_today / pomodoro_list_range / pomodoro_daily_stats /
//   pomodoro_hourly_stats / pomodoro_delete_record / pomodoro_stats_overview / pomodoro_streak
//   + $defs: CreatePomodoroInput / PomodoroRecord / PomodoroTodayStats /
//   PomodoroDailyStat / PomodoroHourlyStat / PomodoroStatsOverview / PomodoroStreakStats
// - contracts/ipc/F2-shell.json shellNative.android: mobile_set_pomodoro_alarm
//   {deadline: epochMs(0=取消), title, body}
// - src/features/pomodoro/types.ts: DEFAULT_POMODORO_SETTINGS
import 'dart:convert';

const kPomodoroTypes = ['work', 'short_break', 'long_break'];
const kPomodoroStatuses = ['completed', 'interrupted'];

/// 上游 DEFAULT_POMODORO_SETTINGS（types.ts），环境音/严格模式等 UI 无关项省略
class PomodoroSettings {
  final int workDuration;
  final int shortBreak;
  final int longBreak;
  final int longBreakInterval;
  final bool autoStartBreaks;
  final bool autoStartWork;
  final bool strictMode;
  final bool countUp;
  final int endReminderSeconds;
  final bool androidBackgroundCompletion;
  final int dailyGoal;

  const PomodoroSettings({
    this.workDuration = 25 * 60,
    this.shortBreak = 5 * 60,
    this.longBreak = 15 * 60,
    this.longBreakInterval = 4,
    this.autoStartBreaks = false,
    this.autoStartWork = false,
    this.strictMode = false,
    this.countUp = false,
    this.endReminderSeconds = 0,
    this.androidBackgroundCompletion = false,
    this.dailyGoal = 8,
  });

  factory PomodoroSettings.fromJson(Object? j) {
    final m = (j as Map?)?.cast<String, Object?>() ?? const {};
    const d = PomodoroSettings();
    int intV(String k, int def) => m[k] is int ? m[k] as int : def;
    bool boolV(String k, bool def) => m[k] is bool ? m[k] as bool : def;
    return PomodoroSettings(
      workDuration: intV('workDuration', d.workDuration),
      shortBreak: intV('shortBreak', d.shortBreak),
      longBreak: intV('longBreak', d.longBreak),
      longBreakInterval: intV('longBreakInterval', d.longBreakInterval),
      autoStartBreaks: boolV('autoStartBreaks', d.autoStartBreaks),
      autoStartWork: boolV('autoStartWork', d.autoStartWork),
      strictMode: boolV('strictMode', d.strictMode),
      countUp: boolV('countUp', d.countUp),
      endReminderSeconds: intV('endReminderSeconds', d.endReminderSeconds),
      androidBackgroundCompletion:
          boolV('androidBackgroundCompletion', d.androidBackgroundCompletion),
      dailyGoal: intV('dailyGoal', d.dailyGoal),
    );
  }

  Map<String, Object?> toJson() => {
        'workDuration': workDuration,
        'shortBreak': shortBreak,
        'longBreak': longBreak,
        'longBreakInterval': longBreakInterval,
        'autoStartBreaks': autoStartBreaks,
        'autoStartWork': autoStartWork,
        'strictMode': strictMode,
        'countUp': countUp,
        'endReminderSeconds': endReminderSeconds,
        'androidBackgroundCompletion': androidBackgroundCompletion,
        'dailyGoal': dailyGoal,
      };

  PomodoroSettings copyWith({
    int? workDuration,
    int? shortBreak,
    int? longBreak,
    int? longBreakInterval,
    bool? autoStartBreaks,
    bool? autoStartWork,
    bool? strictMode,
    bool? countUp,
    int? endReminderSeconds,
    bool? androidBackgroundCompletion,
    int? dailyGoal,
  }) =>
      PomodoroSettings(
        workDuration: workDuration ?? this.workDuration,
        shortBreak: shortBreak ?? this.shortBreak,
        longBreak: longBreak ?? this.longBreak,
        longBreakInterval: longBreakInterval ?? this.longBreakInterval,
        autoStartBreaks: autoStartBreaks ?? this.autoStartBreaks,
        autoStartWork: autoStartWork ?? this.autoStartWork,
        strictMode: strictMode ?? this.strictMode,
        countUp: countUp ?? this.countUp,
        endReminderSeconds: endReminderSeconds ?? this.endReminderSeconds,
        androidBackgroundCompletion:
            androidBackgroundCompletion ?? this.androidBackgroundCompletion,
        dailyGoal: dailyGoal ?? this.dailyGoal,
      );
}

/// PomodoroRecord（L13 $defs/PomodoroRecord）
class PomoRecord {
  final String id;
  final String? todoItemId;
  final String startTime;
  final String? endTime;
  final int duration;
  final int actualDuration;
  final String type;
  final String status;
  PomoRecord({
    required this.id,
    this.todoItemId,
    required this.startTime,
    this.endTime,
    required this.duration,
    required this.actualDuration,
    required this.type,
    required this.status,
  });

  factory PomoRecord.fromJson(Object? j) {
    final m = (j as Map?)?.cast<String, Object?>() ?? const {};
    return PomoRecord(
      id: (m['id'] ?? '') as String,
      todoItemId: m['todoItemId'] as String?,
      startTime: (m['startTime'] ?? '') as String,
      endTime: m['endTime'] as String?,
      duration: (m['duration'] ?? 0) as int,
      actualDuration: (m['actualDuration'] ?? 0) as int,
      type: (m['type'] ?? 'work') as String,
      status: (m['status'] ?? 'completed') as String,
    );
  }
}

/// CreatePomodoroInput（L13 $defs/CreatePomodoroInput；startTime/duration/actualDuration 必填）
Map<String, Object?> createPomodoroInput({
  String? todoItemId,
  required String startTime,
  String? endTime,
  required int duration,
  required int actualDuration,
  String? type,
  String? status,
}) =>
    {
      if (todoItemId != null) 'todoItemId': todoItemId,
      'startTime': startTime,
      if (endTime != null) 'endTime': endTime,
      'duration': duration,
      'actualDuration': actualDuration,
      if (type != null) 'type': type,
      if (status != null) 'status': status,
    };

/// PomodoroTodayStats（L13 $defs/PomodoroTodayStats）
class PomoTodayStats {
  final int completedCount;
  final int totalFocusSeconds;
  final int interruptedCount;
  final int completedFocusSeconds;
  PomoTodayStats({
    required this.completedCount,
    required this.totalFocusSeconds,
    required this.interruptedCount,
    required this.completedFocusSeconds,
  });

  factory PomoTodayStats.fromJson(Object? j) {
    final m = (j as Map?)?.cast<String, Object?>() ?? const {};
    return PomoTodayStats(
      completedCount: (m['completedCount'] ?? 0) as int,
      totalFocusSeconds: (m['totalFocusSeconds'] ?? 0) as int,
      interruptedCount: (m['interruptedCount'] ?? 0) as int,
      completedFocusSeconds: (m['completedFocusSeconds'] ?? 0) as int,
    );
  }
}

/// PomodoroDailyStat（L13 $defs；date = 本地 YYYY-MM-DD）
class PomoDailyStat {
  final String date;
  final int completedCount;
  final int focusSeconds;
  final int interruptedCount;
  PomoDailyStat({
    required this.date,
    required this.completedCount,
    required this.focusSeconds,
    required this.interruptedCount,
  });

  factory PomoDailyStat.fromJson(Object? j) {
    final m = (j as Map?)?.cast<String, Object?>() ?? const {};
    return PomoDailyStat(
      date: (m['date'] ?? '') as String,
      completedCount: (m['completedCount'] ?? 0) as int,
      focusSeconds: (m['focusSeconds'] ?? 0) as int,
      interruptedCount: (m['interruptedCount'] ?? 0) as int,
    );
  }
}

/// PomodoroHourlyStat（L13 $defs）
class PomoHourlyStat {
  final int hour;
  final int completedCount;
  final int focusSeconds;
  PomoHourlyStat({
    required this.hour,
    required this.completedCount,
    required this.focusSeconds,
  });

  factory PomoHourlyStat.fromJson(Object? j) {
    final m = (j as Map?)?.cast<String, Object?>() ?? const {};
    return PomoHourlyStat(
      hour: (m['hour'] ?? 0) as int,
      completedCount: (m['completedCount'] ?? 0) as int,
      focusSeconds: (m['focusSeconds'] ?? 0) as int,
    );
  }
}

/// PomodoroStreakStats（L13 $defs/PomodoroStreakStats）
class PomoStreakStats {
  final int currentStreakDays;
  final int longestStreakDays;
  PomoStreakStats({required this.currentStreakDays, required this.longestStreakDays});

  factory PomoStreakStats.fromJson(Object? j) {
    final m = (j as Map?)?.cast<String, Object?>() ?? const {};
    return PomoStreakStats(
      currentStreakDays: (m['currentStreakDays'] ?? 0) as int,
      longestStreakDays: (m['longestStreakDays'] ?? 0) as int,
    );
  }
}

/// PomodoroStatsOverview（pomodoro_stats_overview 结果）
class PomoStatsOverview {
  final PomoTodayStats today;
  final PomoStreakStats streak;
  final List<PomoDailyStat> daily;
  PomoStatsOverview({
    required this.today,
    required this.streak,
    required this.daily,
  });

  factory PomoStatsOverview.fromJson(Object? j) {
    final m = (j as Map?)?.cast<String, Object?>() ?? const {};
    return PomoStatsOverview(
      today: PomoTodayStats.fromJson(m['today']),
      streak: PomoStreakStats.fromJson(m['streak']),
      daily: m['daily'] is List
          ? (m['daily'] as List).map((e) => PomoDailyStat.fromJson(e)).toList()
          : <PomoDailyStat>[],
    );
  }
}

List<PomoRecord> parsePomoRecords(Object? j) => j is List
    ? j.map((e) => PomoRecord.fromJson(e)).toList()
    : <PomoRecord>[];

/// mobile_set_pomodoro_alarm 参数（F2-shell shellNative.android）
/// deadline=0 取消闹钟；>0 为 epoch ms，要求 title/body 非空。
Map<String, Object?> setPomodoroAlarmArgs({
  required int deadline,
  String? title,
  String? body,
}) =>
    {
      'deadline': deadline,
      if (deadline > 0) ...{'title': title ?? '', 'body': body ?? ''},
    };

/// 本地日期 YYYY-MM-DD（上游 api.ts 的本地日分桶口径）
String localDateKey(DateTime dt) =>
    '${dt.year.toString().padLeft(4, '0')}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')}';

/// ISO startTime 解析为本地日期 key；解析失败回退空串
String dateKeyOfStart(String startTime) {
  try {
    return localDateKey(DateTime.parse(startTime).toLocal());
  } catch (_) {
    return '';
  }
}

String fmtDuration(int seconds) {
  final m = seconds ~/ 60, s = seconds % 60;
  final h = m ~/ 60;
  return h > 0 ? '$h:${(m % 60).toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}' : '$m:${s.toString().padLeft(2, '0')}';
}

/// 番茄钟本地会话引擎状态（对齐上游 PomodoroMode/PomodoroStatus）
enum PomoMode { idle, work, shortBreak, longBreak }
enum PomoRunStatus { running, paused }

/// 本地计时引擎（Host 只做记录落库与统计；计时状态在客户端，对齐上游 usePomodoroStore）
class PomodoroEngine {
  PomoMode mode = PomoMode.idle;
  PomoRunStatus status = PomoRunStatus.paused;
  int timeLeft = 0; // 倒计时剩余秒；countUp 工作阶段=已专注秒
  int completedToday = 0;
  int completedWorkInCycle = 0;
  PomodoroSettings settings = const PomodoroSettings();
  String? taskTitle;
  DateTime? _phaseEndsAt;
  DateTime? _phaseStartedAt; // countUp 起算
  int _countUpElapsed = 0;

  bool get isRunning => status == PomoRunStatus.running && mode != PomoMode.idle;
  bool get isCountUp => mode == PomoMode.work && settings.countUp;

  void configure(PomodoroSettings s) => settings = s;

  void startWork({String? title}) {
    taskTitle = title ?? taskTitle;
    mode = PomoMode.work;
    status = PomoRunStatus.running;
    if (settings.countUp) {
      timeLeft = 0;
      _countUpElapsed = 0;
      _phaseStartedAt = DateTime.now();
      _phaseEndsAt = null;
    } else {
      timeLeft = settings.workDuration;
      _phaseEndsAt = DateTime.now().add(Duration(seconds: settings.workDuration));
      _phaseStartedAt = null;
    }
  }

  void _startBreak(PomoMode m) {
    mode = m;
    status = PomoRunStatus.running;
    final secs = m == PomoMode.shortBreak ? settings.shortBreak : settings.longBreak;
    timeLeft = secs;
    _phaseEndsAt = DateTime.now().add(Duration(seconds: secs));
  }

  void pause() {
    if (!isRunning) return;
    status = PomoRunStatus.paused;
    if (isCountUp) {
      final started = _phaseStartedAt;
      if (started != null) {
        _countUpElapsed += DateTime.now().difference(started).inSeconds;
        _phaseStartedAt = null;
      }
    } else {
      final ends = _phaseEndsAt;
      if (ends != null) {
        timeLeft = ends.difference(DateTime.now()).inSeconds.clamp(0, 1 << 31);
        _phaseEndsAt = null;
      }
    }
  }

  void resume() {
    if (mode == PomoMode.idle || status == PomoRunStatus.running) return;
    status = PomoRunStatus.running;
    if (isCountUp) {
      _phaseStartedAt = DateTime.now();
    } else {
      _phaseEndsAt = DateTime.now().add(Duration(seconds: timeLeft));
    }
  }

  /// 返回本阶段自然结束时应落入的记录（工作阶段结束），null = 无需落库
  Map<String, Object?>? tick() {
    if (status != PomoRunStatus.running) return null;
    if (isCountUp) {
      final started = _phaseStartedAt;
      timeLeft = started != null
          ? _countUpElapsed + DateTime.now().difference(started).inSeconds
          : _countUpElapsed;
      return null; // 正计时不自动结束，由 completeWorkEarly 收尾
    }
    final ends = _phaseEndsAt;
    if (ends == null) return null;
    timeLeft = ends.difference(DateTime.now()).inSeconds.clamp(0, 1 << 31);
    if (timeLeft > 0) return null;
    return _completePhase();
  }

  /// 阶段结束/提前收尾：返回工作记录并切换到下一阶段
  Map<String, Object?>? _completePhase() {
    if (mode == PomoMode.work) {
      final record = createPomodoroInput(
        startTime: localDateKey(DateTime.now()), // 占位，真实调用方覆盖为 ISO
        duration: settings.workDuration,
        actualDuration: settings.workDuration,
        type: 'work',
        status: 'completed',
      );
      completedToday++;
      completedWorkInCycle++;
      final next =
          (completedWorkInCycle % settings.longBreakInterval == 0)
              ? PomoMode.longBreak
              : PomoMode.shortBreak;
      if (settings.autoStartBreaks) {
        _startBreak(next);
      } else {
        mode = PomoMode.idle;
        status = PomoRunStatus.paused;
        timeLeft = 0;
      }
      return record;
    }
    // 休息结束
    if (settings.autoStartWork) {
      startWork();
    } else {
      mode = PomoMode.idle;
      status = PomoRunStatus.paused;
      timeLeft = 0;
    }
    return null;
  }

  /// 提前完成专注：记录实际时长并切休息
  Map<String, Object?>? completeWorkEarly() {
    if (mode != PomoMode.work) return null;
    pause();
    final actual = isCountUp ? timeLeft : (settings.workDuration - timeLeft);
    if (actual <= 0) return null;
    final record = createPomodoroInput(
      startTime: localDateKey(DateTime.now()),
      duration: actual,
      actualDuration: actual,
      type: 'work',
      status: 'completed',
    );
    completedToday++;
    completedWorkInCycle++;
    final next = (completedWorkInCycle % settings.longBreakInterval == 0)
        ? PomoMode.longBreak
        : PomoMode.shortBreak;
    if (settings.autoStartBreaks) {
      _startBreak(next);
    } else {
      mode = PomoMode.idle;
      status = PomoRunStatus.paused;
      timeLeft = 0;
    }
    return record;
  }

  /// 中断当前工作（不切换阶段）
  Map<String, Object?>? interruptWork() {
    if (mode != PomoMode.work) return null;
    final wasCountUp = isCountUp;
    pause();
    final actual = wasCountUp
        ? timeLeft
        : settings.workDuration - timeLeft;
    mode = PomoMode.idle;
    status = PomoRunStatus.paused;
    timeLeft = 0;
    if (actual <= 0) return null;
    return createPomodoroInput(
      startTime: localDateKey(DateTime.now()),
      duration: actual,
      actualDuration: actual,
      type: 'work',
      status: 'interrupted',
    );
  }

  /// 当前阶段剩余告警 deadline（epoch ms）；0 = 无（对齐上游 androidBackgroundAlarm sync）
  int currentAlarmDeadline() {
    if (!isRunning || !settings.androidBackgroundCompletion) return 0;
    if (isCountUp) return 0;
    return _phaseEndsAt?.millisecondsSinceEpoch ?? 0;
  }
}

Map<String, Object?> decodeJsonObj(String json) =>
    (jsonDecode(json) as Map).cast<String, Object?>();
