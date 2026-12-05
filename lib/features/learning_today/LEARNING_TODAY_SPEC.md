# B7-learning-today SPEC（上游出处）

## 三线汇总口径（src/features/learning-today/todayLearning.ts loadTodayLearning）
- cards = fsrs_get_stats().due（L15 $defs/FsrsStats，camelCase）
- mistakes = review_plan_get_stats({examId:null}).due_today（L15 $defs/ReviewStats，snake_case）
- notes = 笔记 study_review_date ≤ 今天的条数（本端暂未接 dstu 遍历，显示 0，记为缺口）
## 到期错题复习（dueMistakesReview.ts loadDueMistakeItems）
- review_plan_get_due({examId:null,untilDate:null}) → {plans: ReviewPlan[]}
- 逐条 qbank_get_question({questionId}) 配题；题目缺失计入 missing 并跳过
## 学习时长对账（src/components/LearningHeatmap/studyTimeReconciliation.ts reconcileStudyWindow 的 Dart 移植）
- 输入：study_time_range(from,to)→StudyTimeDay[]{date,seconds}（在场计时）
  + pomodoro_daily_stats(days)→PomodoroDailyStat（番茄计时）
  + fsrs_get_review_statistics(days).dailyReviews→FsrsDailyReviewStat{date,total,studyMs}（闪卡计时，ms→s）
- 聚合：单日取三个计时来源最大值（保守下界，不双算重叠计时器）；
  番茄 completed/闪卡 total 在当日无活动记录时补为活动数；activeDays/timedDays 封顶 maxDays
- 展示口径：≥60s=duration；<60s 但有活动=activity；仅短计时无活动=seconds；全空=empty
## 命令（L15-review-analytics.json）
fsrs_get_stats / review_plan_get_stats / review_plan_get_due / study_time_range /
fsrs_get_review_statistics / pomodoro_daily_stats(见 POMODORO_SPEC)

## 已知缺口
- 到期笔记需 dstu list 遍历 metadata.study_review_date，本批未实现（显示 0）
- 上游 Host bug：fsrs_get_review_statistics 返回值违反自家契约（must NOT have additional properties），
  e2e 记 FAIL；UI 已 catch 降级（对账缺闪卡时长仍可出卡片）
