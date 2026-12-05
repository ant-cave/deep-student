// dashboard_model.dart — 学习桌面（移动端摘要版）数据模型 + 聚合解析
// 协议出处（上游只读精读）:
// - 上游 UI: src/features/learning-today/dashboardWidgets.tsx（今日概览卡片流）
//   + src/features/study-space/（学习桌面聚合概念）
// - 聚合数据全部来自已有协议命令（本工程各模块已实现的同一批）:
//   study_time_range(from,to) -> [{date,seconds}]      L13
//   pomodoro_daily_stats(days) -> [{date,completed,...}] L13
//   fsrs_get_stats {} / fsrs_get_review_statistics {days}  L15
//   review_plan_get_stats {examId} / review_plan_get_due {examId,untilDate} L15
//   insight_list {status,limit} -> InsightCard[]        L15
//   chat_v2_list_sessions {limit}                       L04
// 设计：移动端「今日概览卡片流」——每卡片一路数据源，局部失败不阻塞整体。
import 'dart:convert';

/// 单卡片聚合结果
class DashCard {
  final String id;
  final String title;
  final bool ok;
  final String? error;
  final Map<String, Object?> data;

  const DashCard({
    required this.id,
    required this.title,
    required this.ok,
    this.error,
    this.data = const {},
  });
}

/// 今日概览快照（各源独立 ok/error）
class DashboardSnapshot {
  final DashCard studyCard; // 今日学习时长
  final DashCard pomodoroCard; // 番茄钟今日
  final DashCard reviewCard; // 复习队列
  final DashCard insightCard; // 活跃洞察数
  final DashCard sessionCard; // 最近会话

  const DashboardSnapshot({
    required this.studyCard,
    required this.pomodoroCard,
    required this.reviewCard,
    required this.insightCard,
    required this.sessionCard,
  });

  List<DashCard> get cards =>
      [studyCard, pomodoroCard, reviewCard, insightCard, sessionCard];

  int get okCount => cards.where((c) => c.ok).length;
  int get failCount => cards.length - okCount;
}

String isoDate(DateTime d) {
  final m = d.month.toString().padLeft(2, '0');
  final day = d.day.toString().padLeft(2, '0');
  return '${d.year}-$m-$day';
}

/// study_time_range → 今日秒数/小时
DashCard parseStudyCard(Object? decoded, String todayKey) {
  try {
    final list = decoded as List? ?? const [];
    Map? today;
    for (final e in list) {
      if (e is Map && (e['date'] ?? '') == todayKey) today = e.cast<String, Object?>();
    }
    final secs = today?['seconds'] is int ? today!['seconds'] as int : 0;
    return DashCard(
      id: 'study',
      title: '今日学习',
      ok: true,
      data: {
        'seconds': secs,
        'hours': secs / 3600.0,
        'formatted': secs >= 3600
            ? '${(secs / 3600).toStringAsFixed(1)} 小时'
            : '${(secs / 60).round()} 分钟',
      },
    );
  } catch (e) {
    return const DashCard(id: 'study', title: '今日学习', ok: false, error: '解析失败');
  }
}

/// pomodoro_daily_stats → 今日完成数
DashCard parsePomodoroCard(Object? decoded, String todayKey) {
  try {
    final list = decoded as List? ?? const [];
    Map? today;
    for (final e in list) {
      if (e is Map && ((e['date'] ?? '') == todayKey)) {
        today = e.cast<String, Object?>();
      }
    }
    // 字段名兼容 completed / completed_count / workCount
    final completed = (today?['completed'] ??
            today?['completed_count'] ??
            today?['workCount'] ??
            0) as int;
    final minutes = (today?['minutes'] ??
            today?['total_minutes'] ??
            today?['focusMinutes'] ??
            0) as int;
    return DashCard(
      id: 'pomodoro',
      title: '番茄钟',
      ok: true,
      data: {'completed': completed, 'minutes': minutes},
    );
  } catch (_) {
    return const DashCard(id: 'pomodoro', title: '番茄钟', ok: false, error: '解析失败');
  }
}

/// review_plan_get_due → 今日到期复习数
/// 实测 host 返回包装对象 {plans:[], total, has_more}；兼容裸数组
DashCard parseReviewCard(Object? decoded) {
  try {
    Object? list;
    if (decoded is Map) {
      list = decoded['plans'] ?? decoded['items'] ?? const [];
    } else if (decoded is List) {
      list = decoded;
    } else {
      return const DashCard(id: 'review', title: '待复习', ok: false, error: '响应结构未知');
    }
    return DashCard(
      id: 'review',
      title: '待复习',
      ok: true,
      data: {'dueCount': (list as List).length, 'total': decoded is Map ? decoded['total'] : null},
    );
  } catch (_) {
    return const DashCard(id: 'review', title: '待复习', ok: false, error: '解析失败');
  }
}

/// insight_list → 活跃洞察数
DashCard parseInsightCard(Object? decoded) {
  try {
    final list = decoded as List? ?? const [];
    return DashCard(
      id: 'insight',
      title: '活跃洞察',
      ok: true,
      data: {'count': list.length},
    );
  } catch (_) {
    return const DashCard(id: 'insight', title: '活跃洞察', ok: false, error: '解析失败');
  }
}

/// chat_v2_list_sessions → 最近会话数
DashCard parseSessionCard(Object? decoded) {
  try {
    final list = decoded as List? ?? const [];
    return DashCard(
      id: 'sessions',
      title: '最近会话',
      ok: true,
      data: {'count': list.length},
    );
  } catch (_) {
    return const DashCard(id: 'sessions', title: '最近会话', ok: false, error: '解析失败');
  }
}

/// 失败卡片构造
DashCard failCard(String id, String title, String error) =>
    DashCard(id: id, title: title, ok: false, error: error);
