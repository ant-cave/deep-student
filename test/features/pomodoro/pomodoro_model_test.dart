import 'package:flutter_test/flutter_test.dart';

import 'package:ds_flutter_client/features/pomodoro/pomodoro_model.dart';

void main() {
  group('PomodoroSettings', () {
    test('默认值对齐上游 DEFAULT_POMODORO_SETTINGS', () {
      const s = PomodoroSettings();
      expect(s.workDuration, 25 * 60);
      expect(s.shortBreak, 5 * 60);
      expect(s.longBreak, 15 * 60);
      expect(s.longBreakInterval, 4);
      expect(s.dailyGoal, 8);
      expect(s.androidBackgroundCompletion, false);
    });

    test('fromJson 容忍缺失字段回退默认', () {
      final s = PomodoroSettings.fromJson({'workDuration': 1500});
      expect(s.workDuration, 1500);
      expect(s.dailyGoal, 8);
    });

    test('copyWith', () {
      const s = PomodoroSettings();
      expect(s.copyWith(dailyGoal: 4).dailyGoal, 4);
      expect(s.copyWith(dailyGoal: 4).workDuration, s.workDuration);
    });
  });

  group('PomoRecord 解析', () {
    test('PomodoroRecord 全字段', () {
      final r = PomoRecord.fromJson({
        'id': 'r1',
        'todoItemId': 't1',
        'startTime': '2026-12-05T09:00:00',
        'endTime': '2026-12-05T09:25:00',
        'duration': 1500,
        'actualDuration': 1500,
        'type': 'work',
        'status': 'completed',
      });
      expect(r.id, 'r1');
      expect(r.type, 'work');
      expect(r.status, 'completed');
    });

    test('parsePomoRecords 列表', () {
      final l = parsePomoRecords([
        {'id': 'a', 'startTime': 'x', 'duration': 1, 'actualDuration': 1},
        {'id': 'b', 'startTime': 'y', 'duration': 2, 'actualDuration': 2, 'status': 'interrupted'},
      ]);
      expect(l.length, 2);
      expect(l[1].status, 'interrupted');
      expect(parsePomoRecords(null).isEmpty, true);
    });
  });

  group('stats 解析（L13 defs)', () {
    test('PomoTodayStats', () {
      final t = PomoTodayStats.fromJson({
        'completedCount': 3,
        'totalFocusSeconds': 4500,
        'interruptedCount': 1,
        'completedFocusSeconds': 4400,
      });
      expect(t.completedCount, 3);
      expect(t.completedFocusSeconds, 4400);
    });

    test('PomoStatsOverview', () {
      final o = PomoStatsOverview.fromJson({
        'today': {'completedCount': 1, 'totalFocusSeconds': 60, 'interruptedCount': 0, 'completedFocusSeconds': 60},
        'streak': {'currentStreakDays': 2, 'longestStreakDays': 9},
        'daily': [
          {'date': '2026-12-04', 'completedCount': 2, 'focusSeconds': 3000, 'interruptedCount': 0},
          {'date': '2026-12-05', 'completedCount': 1, 'focusSeconds': 1500, 'interruptedCount': 1},
        ],
        'weekly': [],
      });
      expect(o.streak.longestStreakDays, 9);
      expect(o.daily.length, 2);
      expect(o.daily[0].date, '2026-12-04');
    });
  });

  group('闹钟参数（F2-shell mobile_set_pomodoro_alarm）', () {
    test('deadline>0 带 title/body', () {
      final a = setPomodoroAlarmArgs(deadline: 1, title: 'T', body: 'B');
      expect(a['deadline'], 1);
      expect(a['title'], 'T');
      expect(a['body'], 'B');
    });

    test('deadline=0 取消', () {
      final a = setPomodoroAlarmArgs(deadline: 0);
      expect(a['deadline'], 0);
      expect(a.containsKey('title'), false);
    });
  });

  group('日期工具', () {
    test('localDateKey 本地 YYYY-MM-DD', () {
      expect(localDateKey(DateTime(2026, 12, 5)), '2026-12-05');
      expect(localDateKey(DateTime(2026, 1, 2)), '2026-01-02');
    });

    test('dateKeyOfStart 解析失败回退空串', () {
      expect(dateKeyOfStart('not-a-date'), '');
    });
  });

  group('PomodoroEngine', () {
    test('startWork 进入 running 且倒计时递减', () async {
      final e = PomodoroEngine()..configure(const PomodoroSettings(workDuration: 60));
      e.startWork();
      expect(e.isRunning, true);
      await Future<void>.delayed(const Duration(milliseconds: 1200));
      e.tick();
      expect(e.timeLeft, lessThan(60));
      // 未到期不落库
      expect(e.completedToday, 0);
    });

    test('pause/resume 剩余时间守恒', () async {
      final e = PomodoroEngine()..configure(const PomodoroSettings(workDuration: 600));
      e.startWork();
      e.pause();
      final left = e.timeLeft;
      e.resume();
      e.pause();
      expect(e.timeLeft, lessThanOrEqualTo(left));
      expect(e.mode, PomoMode.work);
    });

    test('interruptWork 产出 interrupted 记录并回 idle', () {
      final e = PomodoroEngine()..configure(const PomodoroSettings(workDuration: 600));
      e.startWork();
      e.pause();
      e.timeLeft = 300; // 已专注 300s
      final rec = e.interruptWork();
      expect(rec, isNotNull);
      expect(rec!['status'], 'interrupted');
      expect(rec['actualDuration'], 300);
      expect(e.mode, PomoMode.idle);
    });

    test('completeWorkEarly 产出 completed + 实际时长', () {
      final e = PomodoroEngine()..configure(const PomodoroSettings(workDuration: 600));
      e.startWork();
      e.pause();
      e.timeLeft = 420; // 实际 180s
      final rec = e.completeWorkEarly();
      expect(rec, isNotNull);
      expect(rec!['status'], 'completed');
      expect(rec['actualDuration'], 180);
      expect(e.completedToday, 1);
    });

    test('longBreakInterval 切长休', () {
      final e = PomodoroEngine()
        ..configure(const PomodoroSettings(workDuration: 600, longBreakInterval: 2, shortBreak: 60, longBreak: 120));
      e.startWork();
      e.pause();
      e.timeLeft = 0;
      e.completeWorkEarly();
      // completedWorkInCycle=1 → short break 不自动开始则 idle
      expect(e.mode, PomoMode.idle);
      // 第二个番茄后应进入长休
      e.startWork();
      e.pause();
      e.timeLeft = 0;
      e.completeWorkEarly();
      expect(e.completedWorkInCycle, 2);
    });

    test('currentAlarmDeadline: 关闭后台完成=0, 运行中=countdown end', () {
      final e = PomodoroEngine()..configure(const PomodoroSettings(workDuration: 600));
      e.startWork();
      expect(e.currentAlarmDeadline(), 0); // 默认关闭
      e.configure(const PomodoroSettings(workDuration: 600, androidBackgroundCompletion: true));
      expect(e.currentAlarmDeadline(), greaterThan(0));
      e.pause();
      expect(e.currentAlarmDeadline(), 0);
    });

    test('countUp 正计时', () {
      final e = PomodoroEngine()
        ..configure(const PomodoroSettings(workDuration: 600, countUp: true));
      e.startWork();
      expect(e.isCountUp, true);
      expect(e.timeLeft, 0);
      e.pause();
      e.timeLeft = 100;
      final rec = e.completeWorkEarly();
      expect(rec!['actualDuration'], 100);
    });
  });
}
