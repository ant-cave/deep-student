import 'package:flutter_test/flutter_test.dart';

import 'package:ds_flutter_client/features/learning_today/learning_today_model.dart';

void main() {
  group('解析（L15 契约）', () {
    test('FsrsStats（camelCase due/total）', () {
      final s = FsrsStats.fromJson({'due': 12, 'total': 100, 'reviewsToday': 3});
      expect(s.due, 12);
      expect(s.total, 100);
    });

    test('ReviewPlanStats（snake_case due_today）', () {
      final s = ReviewPlanStats.fromJson(
          {'total_plans': 30, 'due_today': 5, 'overdue_count': 2});
      expect(s.dueToday, 5);
      expect(s.totalPlans, 30);
    });

    test('ReviewPlanItem', () {
      final p = ReviewPlanItem.fromJson({
        'id': 'p1',
        'question_id': 'q1',
        'exam_id': 'e1',
        'next_review_date': '2026-12-05',
        'status': 'reviewing',
        'consecutive_failures': 2,
        'is_difficult': true,
      });
      expect(p.questionId, 'q1');
      expect(p.isDifficult, true);
    });

    test('TodayLearning.fromJson', () {
      final t = TodayLearning.fromJson({
        'cards': 4, 'mistakes': 6, 'notes': 1,
        'dueNotes': [{'id': 'n1', 'name': '笔记A', 'reviewDate': '2026-12-05'}],
        'cardsTotal': 50, 'plansTotal': 30,
      });
      expect(t.total, 11);
      expect(t.dueNotes.first.name, '笔记A');
    });
  });

  group('reconcileStudyWindow（上游 studyTimeReconciliation 移植）', () {
    ReconcileStudyWindowInput input({
      List<StudyTimeDay> study = const [],
      List<PomoDailyLite> pomo = const [],
      List<FsrsDailyReview> fsrs = const [],
      int pendingToday = 0,
      String start = '2026-11-29',
      String end = '2026-12-05',
    }) =>
        ReconcileStudyWindowInput(
            startKey: start, endKey: end, maxDays: 7,
            studyTimeDaily: study, pomodoroDaily: pomo, fsrsDailyReviews: fsrs,
            pendingTodaySeconds: pendingToday);

    test('单日取计时来源最大值，不双算重叠计时器', () {
      final r = reconcileStudyWindow(input(
        study: [StudyTimeDay(date: '2026-12-05', seconds: 600)],
        pomo: [PomoDailyLite(date: '2026-12-05', focusSeconds: 900, completedCount: 2)],
        fsrs: [FsrsDailyReview(date: '2026-12-05', total: 10, studyMs: 300000)],
      ));
      expect(r.studySeconds, 900); // max(600, 900, 300)
      expect(r.timedDays, 1);
      expect(r.activeDays, 1);
    });

    test('多日累加各自最大值', () {
      final r = reconcileStudyWindow(input(
        study: [StudyTimeDay(date: '2026-12-01', seconds: 1200)],
        pomo: [PomoDailyLite(date: '2026-12-02', focusSeconds: 300, completedCount: 1)],
      ));
      expect(r.studySeconds, 1500);
      expect(r.activeDays, 2);
      expect(r.timedDays, 2);
    });

    test('studyMs 毫秒换算秒', () {
      final r = reconcileStudyWindow(input(
        fsrs: [FsrsDailyReview(date: '2026-12-03', total: 5, studyMs: 45000)],
      ));
      expect(r.studySeconds, 45);
      expect(r.displayMode, StudyDisplayMode.seconds); // <60s 且有活动
    });

    test('纯活动无计时 → activity 口径', () {
      final r = reconcileStudyWindow(input(
        pomo: [PomoDailyLite(date: '2026-12-04', focusSeconds: 0, completedCount: 3)],
      ));
      expect(r.studySeconds, 0);
      expect(r.totalActivities, 3);
      expect(r.activeDays, 1);
      expect(r.displayMode, StudyDisplayMode.activity);
    });

    test('区间外数据不计入', () {
      final r = reconcileStudyWindow(input(
        study: [StudyTimeDay(date: '2026-11-01', seconds: 99999)],
      ));
      expect(r.studySeconds, 0);
      expect(r.displayMode, StudyDisplayMode.empty);
    });

    test('>=60s 展示时长口径', () {
      final r = reconcileStudyWindow(input(
        study: [StudyTimeDay(date: '2026-12-05', seconds: 3600)],
      ));
      expect(r.displayMode, StudyDisplayMode.duration);
    });

    test('activeDays 封顶 maxDays', () {
      final days = List.generate(
          10,
          (i) => PomoDailyLite(
              date: '2026-11-2${i + 1}',
              focusSeconds: 100 + i,
              completedCount: 1));
      final r = reconcileStudyWindow(ReconcileStudyWindowInput(
        startKey: '2026-11-21', endKey: '2026-12-05', maxDays: 7,
        pomodoroDaily: days,
      ));
      expect(r.activeDays, 7);
    });

    test('pendingTodaySeconds 并入 endKey', () {
      final r = reconcileStudyWindow(input(
        pendingToday: 120,
      ));
      expect(r.studySeconds, 120);
      expect(r.timedDays, 1);
    });
  });

  group('fmtStudySeconds', () {
    test('分级展示', () {
      expect(fmtStudySeconds(30), '30 秒');
      expect(fmtStudySeconds(90), '1 分钟');
      expect(fmtStudySeconds(3660), '1.0 小时');
    });
  });
}
