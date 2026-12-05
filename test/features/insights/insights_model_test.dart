// insights_model_test.dart — 学习洞察协议解析单测（数据样例出自 L14/L15 契约）
import 'package:flutter_test/flutter_test.dart';
import 'package:ds_flutter_client/features/insights/insights_model.dart';

void main() {
  group('StudyTimeDay / study_time_range 解析', () {
    test('契约 {date, seconds}', () {
      final list = parseStudyTimeRange([
        {'date': '2026-12-04', 'seconds': 3600},
        {'date': '2026-12-05', 'seconds': 1800},
      ]);
      expect(list.length, 2);
      expect(list[0].date, '2026-12-04');
      expect(list[0].seconds, 3600);
      expect(list[0].hours, 1.0);
      expect(list[1].seconds, 1800);
    });

    test('JSON 字符串二次解析', () {
      final list =
          parseStudyTimeRange('[{"date":"2026-12-05","seconds":60}]');
      expect(list.single.seconds, 60);
    });

    test('空/非法输入', () {
      expect(parseStudyTimeRange(null), isEmpty);
      expect(parseStudyTimeRange('junk'), isEmpty);
      expect(parseStudyTimeRange([]), isEmpty);
    });
  });

  group('ActivityHeatmapPoint 解析', () {
    test('契约 {date,count,correct_count,level}', () {
      final pts = parseHeatmap([
        {'date': '2026-12-05', 'count': 12, 'correct_count': 9, 'level': 2},
        {'date': '2026-12-04', 'count': 0, 'correct_count': 0, 'level': 0},
      ]);
      expect(pts.length, 2);
      expect(pts[0].count, 12);
      expect(pts[0].correctCount, 9);
      expect(pts[0].level, 2);
      expect(pts[1].count, 0);
    });
    test('字符串输入', () {
      expect(parseHeatmap('[{"date":"d","count":1,"correct_count":1,"level":1}]').length, 1);
    });
  });

  group('LearningTrendPoint 解析', () {
    test('契约 {date,attempt_count,correct_count,correct_rate}', () {
      final pts = parseTrend([
        {'date': '2026-12-05', 'attempt_count': 10, 'correct_count': 8, 'correct_rate': 0.8},
      ]);
      expect(pts.single.attemptCount, 10);
      expect(pts.single.correctCount, 8);
      expect(pts.single.correctRate, closeTo(0.8, 1e-9));
    });
  });

  group('MasteryOverviewSummary 解析（camelCase 契约）', () {
    test('conceptCount/weakCount/avgScore/weakest', () {
      final m = parseMastery({
        'conceptCount': 12,
        'weakCount': 3,
        'avgScore': 0.72,
        'weakest': [
          {
            'conceptKey': '二次函数',
            'score': 0.4,
            'streak': 1,
            'total': 10,
            'wrongCount': 6,
            'lastSignalAt': '2026-12-05T00:00:00Z',
          }
        ],
        'todayPriorityReview': [],
      });
      expect(m, isNotNull);
      expect(m!.conceptCount, 12);
      expect(m.weakCount, 3);
      expect(m.avgScore, closeTo(0.72, 1e-9));
      expect(m.weakest.single.conceptKey, '二次函数');
      expect(m.weakest.single.wrongCount, 6);
      expect(m.weakest.single.score, closeTo(0.4, 1e-9));
    });
    test('非法输入 null', () {
      expect(parseMastery(null), isNull);
      expect(parseMastery('bad'), isNull);
    });
  });

  group('CheckInCalendar 解析', () {
    test('契约 {streak_days, month_check_in_days, month_total_questions, days[]}', () {
      final c = parseCheckIn({
        'exam_id': null,
        'year': 2026,
        'month': 12,
        'days': [
          {'date': '2026-12-04', 'exam_id': null, 'question_count': 8, 'correct_count': 6, 'study_duration_seconds': 900, 'target_achieved': true},
          {'date': '2026-12-05', 'exam_id': null, 'question_count': 5, 'correct_count': 5, 'study_duration_seconds': 300, 'target_achieved': false},
        ],
        'streak_days': 2,
        'month_check_in_days': 2,
        'month_total_questions': 13,
        'month_focus_seconds': 1200,
      });
      expect(c, isNotNull);
      expect(c!.streakDays, 2);
      expect(c.monthCheckInDays, 2);
      expect(c.monthTotalQuestions, 13);
      expect(c.monthFocusSeconds, 1200);
      expect(c.days.length, 2);
      expect(c.days[0].date, '2026-12-04');
      expect(c.days[0].seconds, 8); // question_count 映射到 seconds 字段承载
    });
  });

  group('InsightsSnapshot 汇总口径', () {
    test('totalStudySeconds/totalAttempts/totalCorrect/activeDays', () {
      final snap = InsightsSnapshot(
        studyDays: [
          StudyTimeDay(date: '2026-12-04', seconds: 1800),
          StudyTimeDay(date: '2026-12-05', seconds: 600),
        ],
        heatmap: [
          ActivityHeatmapPoint(date: '2026-12-04', count: 5, correctCount: 3, level: 1),
          ActivityHeatmapPoint(date: '2026-12-05', count: 0, correctCount: 0, level: 0),
        ],
        trend: [
          LearningTrendPoint(date: '2026-12-04', attemptCount: 5, correctCount: 3, correctRate: 0.6),
          LearningTrendPoint(date: '2026-12-05', attemptCount: 5, correctCount: 4, correctRate: 0.8),
        ],
      );
      expect(snap.totalStudySeconds, 2400);
      expect(snap.totalAttempts, 10);
      expect(snap.totalCorrect, 7);
      expect(snap.activeDays, 1); // count>0 才算活跃
    });
    test('空快照', () {
      final snap = InsightsSnapshot(studyDays: [], heatmap: [], trend: []);
      expect(snap.totalAttempts, 0);
      expect(snap.activeDays, 0);
    });
  });

  test('isoDate 格式化', () {
    expect(isoDate(DateTime(2026, 1, 5)), '2026-01-05');
    expect(isoDate(DateTime(2026, 12, 31)), '2026-12-31');
  });
}
