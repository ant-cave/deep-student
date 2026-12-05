// dashboard_model_test.dart — 学习桌面聚合模型单测
import 'package:flutter_test/flutter_test.dart';
import 'package:ds_flutter_client/features/dashboard/dashboard_model.dart';

void main() {
  const today = '2026-12-05';

  group('parseStudyCard（study_time_range）', () {
    test('命中今日', () {
      final c = parseStudyCard([
        {'date': '2026-12-04', 'seconds': 3600},
        {'date': today, 'seconds': 5400},
      ], today);
      expect(c.ok, true);
      expect(c.data['seconds'], 5400);
      expect(c.data['formatted'], '1.5 小时');
    });
    test('今日无记录 → 0 分钟', () {
      final c = parseStudyCard([
        {'date': '2026-12-04', 'seconds': 3600},
      ], today);
      expect(c.ok, true);
      expect(c.data['seconds'], 0);
      expect(c.data['formatted'], '0 分钟');
    });
    test('under 1h 用分钟', () {
      final c = parseStudyCard([
        {'date': today, 'seconds': 1500},
      ], today);
      expect(c.data['formatted'], '25 分钟');
    });
    test('非数组容错', () {
      expect(parseStudyCard(null, today).ok, true); // null → 空列表，仍 ok
      expect(parseStudyCard('bad', today).ok, false);
    });
  });

  group('parsePomodoroCard（pomodoro_daily_stats 字段名兼容）', () {
    test('completed 字段', () {
      final c = parsePomodoroCard([
        {'date': today, 'completed': 4, 'minutes': 100},
      ], today);
      expect(c.data['completed'], 4);
      expect(c.data['minutes'], 100);
    });
    test('completed_count 兼容', () {
      final c = parsePomodoroCard([
        {'date': today, 'completed_count': 2, 'total_minutes': 50},
      ], today);
      expect(c.data['completed'], 2);
      expect(c.data['minutes'], 50);
    });
    test('workCount 兼容', () {
      final c = parsePomodoroCard([
        {'date': today, 'workCount': 1, 'focusMinutes': 25},
      ], today);
      expect(c.data['completed'], 1);
    });
    test('今日缺席 → 0', () {
      final c = parsePomodoroCard([], today);
      expect(c.ok, true);
      expect(c.data['completed'], 0);
    });
  });

  group('parseReviewCard / parseInsightCard / parseSessionCard', () {
    test('计数为列表长度', () {
      expect(parseReviewCard([1, 2, 3]).data['dueCount'], 3);
      expect(parseInsightCard([{'id': 'i'}]).data['count'], 1);
      expect(parseSessionCard(null).data['count'], 0);
    });
    test('review 包装对象 {plans,total,has_more}（实测 host 结构）', () {
      final c = parseReviewCard({'plans': [1, 2], 'total': 2, 'has_more': false});
      expect(c.ok, true);
      expect(c.data['dueCount'], 2);
      expect(c.data['total'], 2);
    });
    test('非数组容错 → fail 卡片', () {
      expect(parseReviewCard('bad').ok, false);
      expect(parseInsightCard(42).ok, false);
      expect(parseSessionCard({}).ok, false);
    });
  });

  group('DashboardSnapshot', () {
    test('okCount/failCount 统计', () {
      const s = DashboardSnapshot(
        studyCard: DashCard(id: 'study', title: '今日学习', ok: true, data: {'seconds': 1}),
        pomodoroCard: DashCard(id: 'pomodoro', title: '番茄钟', ok: true),
        reviewCard: DashCard(id: 'review', title: '待复习', ok: false, error: 'x'),
        insightCard: DashCard(id: 'insight', title: '活跃洞察', ok: true),
        sessionCard: DashCard(id: 'sessions', title: '最近会话', ok: false, error: 'y'),
      );
      expect(s.cards.length, 5);
      expect(s.okCount, 3);
      expect(s.failCount, 2);
    });
  });

  group('failCard / isoDate', () {
    test('failCard 构造', () {
      final c = failCard('study', '今日学习', '连接超时');
      expect(c.ok, false);
      expect(c.error, '连接超时');
    });
    test('isoDate 补零', () {
      expect(isoDate(DateTime(2026, 1, 5)), '2026-01-05');
      expect(isoDate(DateTime(2026, 12, 25)), '2026-12-25');
    });
  });
}
