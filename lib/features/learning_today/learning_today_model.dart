// learning_today_model.dart — 今日学习汇总模型 + 学习时长对账
// 协议出处（上游只读精读）:
// - src/features/learning-today/todayLearning.ts: loadTodayLearning 三线汇总口径
//   cards = fsrs_get_stats().due；mistakes = review_plan_get_stats({examId:null}).due_today；
//   notes = 笔记 study_review_date ≤ 今天
// - src/features/learning-today/dueMistakesReview.ts: review_plan_get_due({examId:null,untilDate:null})
//   + qbank_get_question({questionId}) 批量取题
// - src/components/LearningHeatmap/studyTimeReconciliation.ts: reconcileStudyWindow
//   单日取 presence/pomodoro/fsrs 各计时来源最大值（不双算重叠计时器），ms→秒换算
// - contracts/ipc/L15-review-analytics.json: FsrsStats / ReviewStats / ReviewPlan /
//   FsrsReviewStatistics.dailyReviews(FsrsDailyReviewStat{date,total,studyMs}) /
//   study_time_range(from,to) → StudyTimeDay[]{date,seconds}
import 'dart:convert';

/// FsrsStats（L15 $defs/FsrsStats，camelCase）
class FsrsStats {
  final int due;
  final int total;
  final int reviewsToday;
  FsrsStats({required this.due, required this.total, required this.reviewsToday});

  factory FsrsStats.fromJson(Object? j) {
    final m = (j as Map?)?.cast<String, Object?>() ?? const {};
    return FsrsStats(
      due: (m['due'] ?? 0) as int,
      total: (m['total'] ?? 0) as int,
      reviewsToday: (m['reviewsToday'] ?? 0) as int,
    );
  }
}

/// ReviewStats（L15 $defs/ReviewStats，snake_case）
class ReviewPlanStats {
  final int totalPlans;
  final int dueToday;
  final int overdueCount;
  ReviewPlanStats({
    required this.totalPlans,
    required this.dueToday,
    required this.overdueCount,
  });

  factory ReviewPlanStats.fromJson(Object? j) {
    final m = (j as Map?)?.cast<String, Object?>() ?? const {};
    return ReviewPlanStats(
      totalPlans: (m['total_plans'] ?? 0) as int,
      dueToday: (m['due_today'] ?? 0) as int,
      overdueCount: (m['overdue_count'] ?? 0) as int,
    );
  }
}

/// ReviewPlan（L15 $defs/ReviewPlan，snake_case）
class ReviewPlanItem {
  final String id;
  final String questionId;
  final String examId;
  final String nextReviewDate;
  final String status;
  final int consecutiveFailures;
  final bool isDifficult;
  ReviewPlanItem({
    required this.id,
    required this.questionId,
    required this.examId,
    required this.nextReviewDate,
    required this.status,
    required this.consecutiveFailures,
    required this.isDifficult,
  });

  factory ReviewPlanItem.fromJson(Object? j) {
    final m = (j as Map?)?.cast<String, Object?>() ?? const {};
    return ReviewPlanItem(
      id: (m['id'] ?? '') as String,
      questionId: (m['question_id'] ?? '') as String,
      examId: (m['exam_id'] ?? '') as String,
      nextReviewDate: (m['next_review_date'] ?? '') as String,
      status: (m['status'] ?? 'learning') as String,
      consecutiveFailures: (m['consecutive_failures'] ?? 0) as int,
      isDifficult: (m['is_difficult'] ?? false) as bool,
    );
  }
}

/// 今日学习汇总（对齐上游 TodayLearning）
class TodayLearning {
  final int cards; // FSRS 到期卡片
  final int mistakes; // FSRS 错题复习 due_today
  final int notes; // 到期笔记数
  final List<DueNote> dueNotes;
  final int? cardsTotal;
  final int? plansTotal;
  TodayLearning({
    required this.cards,
    required this.mistakes,
    required this.notes,
    required this.dueNotes,
    this.cardsTotal,
    this.plansTotal,
  });

  int get total => cards + mistakes + notes;

  factory TodayLearning.fromJson(Object? j) {
    final m = (j as Map?)?.cast<String, Object?>() ?? const {};
    return TodayLearning(
      cards: (m['cards'] ?? 0) as int,
      mistakes: (m['mistakes'] ?? 0) as int,
      notes: (m['notes'] ?? 0) as int,
      dueNotes: m['dueNotes'] is List
          ? (m['dueNotes'] as List)
              .map((e) => DueNote.fromJson(e))
              .toList()
          : <DueNote>[],
      cardsTotal: m['cardsTotal'] as int?,
      plansTotal: m['plansTotal'] as int?,
    );
  }
}

class DueNote {
  final String id;
  final String name;
  final String reviewDate;
  DueNote({required this.id, required this.name, required this.reviewDate});

  factory DueNote.fromJson(Object? j) {
    final m = (j as Map?)?.cast<String, Object?>() ?? const {};
    return DueNote(
      id: (m['id'] ?? '') as String,
      name: (m['name'] ?? '') as String,
      reviewDate: (m['reviewDate'] ?? '') as String,
    );
  }
}

/// 到期错题复习条目（plan + 题目内容；missing = 计划在题目已删）
class DueMistakeItem {
  final ReviewPlanItem plan;
  final Map<String, Object?> question;
  DueMistakeItem({required this.plan, required this.question});
  String get questionContent =>
      (question['content'] ?? question['question'] ?? '') as String;
}

class DueMistakeItems {
  final List<DueMistakeItem> items;
  final int missing;
  DueMistakeItems({required this.items, required this.missing});
}

/// StudyTimeDay（study_time_range 结果元素）
class StudyTimeDay {
  final String date;
  final int seconds;
  StudyTimeDay({required this.date, required this.seconds});

  factory StudyTimeDay.fromJson(Object? j) {
    final m = (j as Map?)?.cast<String, Object?>() ?? const {};
    return StudyTimeDay(date: (m['date'] ?? '') as String, seconds: (m['seconds'] ?? 0) as int);
  }
}

/// FsrsDailyReviewStat（fsrs_get_review_statistics().dailyReviews 元素）
class FsrsDailyReview {
  final String date;
  final int total;
  final int studyMs;
  FsrsDailyReview({required this.date, required this.total, required this.studyMs});

  factory FsrsDailyReview.fromJson(Object? j) {
    final m = (j as Map?)?.cast<String, Object?>() ?? const {};
    return FsrsDailyReview(
      date: (m['date'] ?? '') as String,
      total: (m['total'] ?? 0) as int,
      studyMs: (m['studyMs'] ?? 0) as int,
    );
  }
}

/// reconcileStudyWindow 输入（对齐上游 ReconcileStudyWindowInput）
class ReconcileStudyWindowInput {
  final String startKey;
  final String endKey;
  final int maxDays;
  final List<StudyTimeDay> studyTimeDaily; // presence 计时（study_seconds）
  final List<PomoDailyLite> pomodoroDaily;
  final List<FsrsDailyReview> fsrsDailyReviews;
  final int pendingTodaySeconds;
  ReconcileStudyWindowInput({
    required this.startKey,
    required this.endKey,
    required this.maxDays,
    this.studyTimeDaily = const [],
    this.pomodoroDaily = const [],
    this.fsrsDailyReviews = const [],
    this.pendingTodaySeconds = 0,
  });
}

class PomoDailyLite {
  final String date;
  final int focusSeconds;
  final int completedCount;
  PomoDailyLite({required this.date, required this.focusSeconds, required this.completedCount});
}

enum StudyDisplayMode { duration, activity, seconds, empty }

/// reconcileStudyWindow 输出（对齐上游 ReconciledStudyWindow）
class ReconciledStudyWindow {
  final int studySeconds;
  final int totalActivities;
  final int activeDays;
  final int timedDays;
  final StudyDisplayMode displayMode;
  ReconciledStudyWindow({
    required this.studySeconds,
    required this.totalActivities,
    required this.activeDays,
    required this.timedDays,
    required this.displayMode,
  });
}

int _normPositive(Object? v) {
  final n = v is int ? v : (v is num ? v.toInt() : int.tryParse('$v') ?? 0);
  return n > 0 ? n : 0;
}

bool _inRange(String date, String startKey, String endKey) =>
    date.isNotEmpty && date.compareTo(startKey) >= 0 && date.compareTo(endKey) <= 0;

/// 学习时长对账（上游 studyTimeReconciliation.ts 的 Dart 移植）：
/// 单日取 presence/pomodoro/fsrs 计时最大值作为保守下界（不双算重叠计时器）；
/// 番茄 completed / fsrs total 只在当日无活动时补为活动数；studyMs 毫秒换算秒。
ReconciledStudyWindow reconcileStudyWindow(ReconcileStudyWindowInput input) {
  final presence = <String, int>{};
  final pomodoro = <String, int>{};
  final fsrs = <String, int>{};
  final activities = <String, int>{};
  final allDates = <String>{};

  for (final item in input.studyTimeDaily) {
    if (!_inRange(item.date, input.startKey, input.endKey)) continue;
    final secs = _normPositive(item.seconds);
    if (secs > 0) {
      presence[item.date] = (presence[item.date] ?? 0) + secs;
      allDates.add(item.date);
    }
  }

  final pending = _normPositive(input.pendingTodaySeconds);
  if (pending > 0 && _inRange(input.endKey, input.startKey, input.endKey)) {
    presence[input.endKey] = (presence[input.endKey] ?? 0) + pending;
    allDates.add(input.endKey);
  }

  for (final item in input.pomodoroDaily) {
    if (!_inRange(item.date, input.startKey, input.endKey)) continue;
    if (item.focusSeconds > 0) {
      pomodoro[item.date] = (pomodoro[item.date] ?? 0) + item.focusSeconds;
      allDates.add(item.date);
    }
    if (item.completedCount > 0 && !activities.containsKey(item.date)) {
      activities[item.date] = item.completedCount;
      allDates.add(item.date);
    }
  }

  for (final item in input.fsrsDailyReviews) {
    if (!_inRange(item.date, input.startKey, input.endKey)) continue;
    final reviewSec = (_normPositive(item.studyMs) / 1000).round();
    if (reviewSec > 0) {
      fsrs[item.date] = (fsrs[item.date] ?? 0) + reviewSec;
      allDates.add(item.date);
    }
    if (item.total > 0 && !activities.containsKey(item.date)) {
      activities[item.date] = item.total;
      allDates.add(item.date);
    }
  }

  var studySeconds = 0, totalActivities = 0, timedDays = 0, activeDays = 0;
  for (final date in allDates) {
    final eff = [
      presence[date] ?? 0,
      pomodoro[date] ?? 0,
      fsrs[date] ?? 0,
    ].fold(0, (a, b) => a > b ? a : b); // 单日取最大值（保守下界）
    final acts = activities[date] ?? 0;
    if (eff > 0) {
      studySeconds += eff;
      timedDays++;
    }
    if (acts > 0) totalActivities += acts;
    if (acts > 0 || eff > 0) activeDays++;
  }

  final maxDays = input.maxDays < 1 ? 1 : input.maxDays;
  activeDays = activeDays > maxDays ? maxDays : activeDays;
  timedDays = timedDays > maxDays ? maxDays : timedDays;

  // 展示分级（对齐上游 studyTimeReconciliation）：<60s 有计时用秒数展示，
  // >=60s 用时长；无计时仅有活动数时用 activity。
  final StudyDisplayMode mode;
  if (studySeconds >= 60) {
    mode = StudyDisplayMode.duration;
  } else if (studySeconds > 0) {
    mode = StudyDisplayMode.seconds;
  } else if (totalActivities > 0) {
    mode = StudyDisplayMode.activity;
  } else {
    mode = StudyDisplayMode.empty;
  }

  return ReconciledStudyWindow(
    studySeconds: studySeconds,
    totalActivities: totalActivities,
    activeDays: activeDays,
    timedDays: timedDays,
    displayMode: mode,
  );
}

String fmtStudySeconds(int seconds) {
  if (seconds >= 3600) {
    final h = seconds / 3600;
    return h == h.roundToDouble()
        ? '${h.round()} 小时'
        : '${h.toStringAsFixed(1)} 小时';
  }
  if (seconds >= 60) return '${seconds ~/ 60} 分钟';
  return '$seconds 秒';
}

Map<String, Object?> decodeJsonObj(String json) =>
    (jsonDecode(json) as Map).cast<String, Object?>();
