// insights_model.dart — 学习洞察数据模型 + 协议解析
// 协议出处: contracts/ipc/generated/L14-qbank.ts + L15-review-analytics.ts
import 'dart:convert';

class StudyTimeDay {
  final String date;
  final int seconds;
  StudyTimeDay({required this.date, required this.seconds});

  factory StudyTimeDay.fromJson(Object? j) {
    final m = (j as Map?)?.cast<String, Object?>() ?? const {};
    return StudyTimeDay(
      date: (m['date'] ?? '') as String,
      seconds: (m['seconds'] ?? 0) as int,
    );
  }
  double get hours => seconds / 3600.0;
}

class ActivityHeatmapPoint {
  final String date;
  final int count;
  final int correctCount;
  final int level;
  ActivityHeatmapPoint({
    required this.date,
    required this.count,
    required this.correctCount,
    required this.level,
  });

  factory ActivityHeatmapPoint.fromJson(Object? j) {
    final m = (j as Map?)?.cast<String, Object?>() ?? const {};
    return ActivityHeatmapPoint(
      date: (m['date'] ?? '') as String,
      count: (m['count'] ?? 0) as int,
      correctCount: (m['correct_count'] ?? 0) as int,
      level: (m['level'] ?? 0) as int,
    );
  }
}

class LearningTrendPoint {
  final String date;
  final int attemptCount;
  final int correctCount;
  final double correctRate;
  LearningTrendPoint({
    required this.date,
    required this.attemptCount,
    required this.correctCount,
    required this.correctRate,
  });

  factory LearningTrendPoint.fromJson(Object? j) {
    final m = (j as Map?)?.cast<String, Object?>() ?? const {};
    return LearningTrendPoint(
      date: (m['date'] ?? '') as String,
      attemptCount: (m['attempt_count'] ?? 0) as int,
      correctCount: (m['correct_count'] ?? 0) as int,
      correctRate: ((m['correct_rate'] ?? 0) as num).toDouble(),
    );
  }
}

class MasteryState {
  final String conceptKey;
  final double score;
  final int total;
  final int wrongCount;
  MasteryState({
    required this.conceptKey,
    required this.score,
    required this.total,
    required this.wrongCount,
  });

  factory MasteryState.fromJson(Object? j) {
    final m = (j as Map?)?.cast<String, Object?>() ?? const {};
    return MasteryState(
      conceptKey: (m['conceptKey'] ?? '') as String,
      score: ((m['score'] ?? 0) as num).toDouble(),
      total: (m['total'] ?? 0) as int,
      wrongCount: (m['wrongCount'] ?? 0) as int,
    );
  }
}

class MasteryOverviewSummary {
  final int conceptCount;
  final int weakCount;
  final double avgScore;
  final List<MasteryState> weakest;
  MasteryOverviewSummary({
    required this.conceptCount,
    required this.weakCount,
    required this.avgScore,
    required this.weakest,
  });

  factory MasteryOverviewSummary.fromJson(Object? j) {
    final m = (j as Map?)?.cast<String, Object?>() ?? const {};
    final w = m['weakest'];
    return MasteryOverviewSummary(
      conceptCount: (m['conceptCount'] ?? 0) as int,
      weakCount: (m['weakCount'] ?? 0) as int,
      avgScore: ((m['avgScore'] ?? 0) as num).toDouble(),
      weakest: w is List
          ? w.map((e) => MasteryState.fromJson(e)).toList()
          : <MasteryState>[],
    );
  }
}

class CheckInCalendar {
  final int streakDays;
  final int monthCheckInDays;
  final int monthTotalQuestions;
  final int monthFocusSeconds;
  final List<StudyTimeDay> days; // 复用 date/seconds 承载 question_count 映射
  CheckInCalendar({
    required this.streakDays,
    required this.monthCheckInDays,
    required this.monthTotalQuestions,
    required this.monthFocusSeconds,
    required this.days,
  });

  factory CheckInCalendar.fromJson(Object? j) {
    final m = (j as Map?)?.cast<String, Object?>() ?? const {};
    final d = m['days'];
    return CheckInCalendar(
      streakDays: (m['streak_days'] ?? 0) as int,
      monthCheckInDays: (m['month_check_in_days'] ?? 0) as int,
      monthTotalQuestions: (m['month_total_questions'] ?? 0) as int,
      monthFocusSeconds: (m['month_focus_seconds'] ?? 0) as int,
      days: d is List
          ? d
              .map((e) {
                final mm = (e as Map?)?.cast<String, Object?>() ?? const {};
                return StudyTimeDay(
                  date: (mm['date'] ?? '') as String,
                  seconds: (mm['question_count'] ?? 0) as int,
                );
              })
              .toList()
          : <StudyTimeDay>[],
    );
  }
}

/// 一次看板快照（全部协议数据）
class InsightsSnapshot {
  final List<StudyTimeDay> studyDays;
  final List<ActivityHeatmapPoint> heatmap;
  final List<LearningTrendPoint> trend;
  final MasteryOverviewSummary? mastery;
  final CheckInCalendar? checkIn;
  InsightsSnapshot({
    required this.studyDays,
    required this.heatmap,
    required this.trend,
    this.mastery,
    this.checkIn,
  });

  int get totalStudySeconds =>
      studyDays.fold(0, (acc, d) => acc + d.seconds);
  int get totalAttempts =>
      trend.fold(0, (acc, p) => acc + p.attemptCount);
  int get totalCorrect =>
      trend.fold(0, (acc, p) => acc + p.correctCount);
  int get activeDays => heatmap.where((p) => p.count > 0).length;
}

/// ---- 解析辅助 ----

List<StudyTimeDay> parseStudyTimeRange(Object? decoded) {
  Object? list = decoded;
  if (list is String) {
    try {
      list = jsonDecode(list);
    } catch (_) {
      return const [];
    }
  }
  if (list is List) {
    return list.map((e) => StudyTimeDay.fromJson(e)).toList();
  }
  return const [];
}

List<ActivityHeatmapPoint> parseHeatmap(Object? decoded) {
  Object? list = decoded;
  if (list is String) {
    try {
      list = jsonDecode(list);
    } catch (_) {
      return const [];
    }
  }
  if (list is List) {
    return list.map((e) => ActivityHeatmapPoint.fromJson(e)).toList();
  }
  return const [];
}

List<LearningTrendPoint> parseTrend(Object? decoded) {
  Object? list = decoded;
  if (list is String) {
    try {
      list = jsonDecode(list);
    } catch (_) {
      return const [];
    }
  }
  if (list is List) {
    return list.map((e) => LearningTrendPoint.fromJson(e)).toList();
  }
  return const [];
}

MasteryOverviewSummary? parseMastery(Object? decoded) {
  if (decoded is Map) return MasteryOverviewSummary.fromJson(decoded);
  if (decoded is String) {
    try {
      return MasteryOverviewSummary.fromJson(jsonDecode(decoded));
    } catch (_) {
      return null;
    }
  }
  return null;
}

CheckInCalendar? parseCheckIn(Object? decoded) {
  if (decoded is Map) return CheckInCalendar.fromJson(decoded);
  if (decoded is String) {
    try {
      return CheckInCalendar.fromJson(jsonDecode(decoded));
    } catch (_) {
      return null;
    }
  }
  return null;
}

String isoDate(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
