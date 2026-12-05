# B7-pomodoro SPEC（上游出处）

## 范围
Flutter 客户端番茄钟：本地计时引擎 + Host 记录落库 + 会话统计 + Android 闹钟提醒（降级方案）。

## 协议命令（出处 contracts/ipc/L13-vfs-api.json，rust: crates/dstu-vfs/src/vfs/{todo,pomodoro}_handlers.rs）
- `pomodoro_create_record` args `{input: CreatePomodoroInput}` → PomodoroRecord
  - CreatePomodoroInput 必填 startTime(string)/duration(i32)/actualDuration(i32)，可选 todoItemId/endTime/type/status
- `pomodoro_list_today` {} → PomodoroRecord[]
- `pomodoro_list_range` {startDate, endDate}（YYYY-MM-DD 含两端）→ PomodoroRecord[]
- `pomodoro_get_record` {recordId} → PomodoroRecord|null
- `pomodoro_delete_record` {recordId} → null
- `pomodoro_today_stats` {} → PomodoroTodayStats{completedCount,totalFocusSeconds,interruptedCount,completedFocusSeconds}
- `pomodoro_daily_stats` {days?: u32} → PomodoroDailyStat[]（本地日期分桶 YYYY-MM-DD，无记录天补零）
- `pomodoro_hourly_stats` {days?} → PomodoroHourlyStat[]{hour:u8,completedCount,focusSeconds}
- `pomodoro_stats_overview` {} → {today, streak{currentStreakDays,longestStreakDays}, daily[], weekly[]}
- `pomodoro_streak` → PomodoroStreakStats

## 闹钟（出处 contracts/ipc/F2-shell.json shellNative.android + src/features/pomodoro/androidBackgroundAlarm.ts）
- `mobile_set_pomodoro_alarm` {deadline, title?, body?}：deadline=0 取消；>0 epoch ms，要求 title/body 非空。
- 上游语义：仅当 settings.androidBackgroundCompletion 且 running 且 mode!=idle 时设 deadline=phaseEndsAt，否则设 0 取消。
- **降级方案（本实现）**：`mobile_set_pomodoro_alarm` 是 shellNative.android 命令，WebUI Host 网关无此命令时 invoke 会失败 → 失败静默降级为本地 Timer 前台提醒（应用打开时 tick 触发阶段切换提示），并在设置页标注「后台完成提醒需 Android 壳支持」。

## 计时引擎（出处 src/features/pomodoro/types.ts + stores/usePomodoroStore.ts）
- 模式 idle/work/short_break/long_break；状态 running/paused。
- 默认设置 DEFAULT_POMODORO_SETTINGS：work 25m / short 5m / long 15m / longBreakInterval 4 / autoStart 关 / dailyGoal 8。
- 会话结束后工作阶段落库 type='work' status='completed'（提前完成/中断按实际秒数，interrupted）。
- 计时状态保存在客户端（上游 store 亦为前端 zustand，Host 只存记录与统计）。

## UI
- 三标签：计时器（大圆环 + 开始/暂停/提前完成/中断）｜今日统计｜7 日趋势（daily_stats）+ streak。
- 设置行内可改：时长/自动开始/每日目标/后台提醒开关。

## 已知缺口
- 环境音（noiseEngine）为纯前端 Web Audio，未复刻。
- 沉浸模式/迷你窗为桌面特性，移动端不适用。
- streak 依赖 Host pomodoro_stats_overview；若 Host 版本无该命令则显示「--」。
