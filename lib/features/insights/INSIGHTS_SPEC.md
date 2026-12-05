// INSIGHTS_SPEC — DeepStudent Flutter B6 批次1：学习洞察模块
// 上游出处（/root/deep-student 只读精读）：
// - 协议命令契约:
//   L14-qbank.json: qbank_get_learning_trend / qbank_get_check_in_calendar /
//     qbank_get_activity_heatmap / qbank_get_daily_practice / qbank_get_stats
//   L15-review-analytics.json: study_time_range / study_time_add /
//     mastery_get_overview / review_plan_get_stats
// - 类型定义: contracts/ipc/generated/L14-qbank.ts、L15-review-analytics.ts
// - 上游 UI: src/features/insights/（api.ts，Insight Recall v2 语义卡片）+
//   src/features/study-time（时长统计）
//
// 数据口径（全部来自协议，无本地伪造）：
// - 时长: study_time_range {from,to} → StudyTimeDay[{date,seconds}]
// - 频次: qbank_get_activity_heatmap {request:{year,exam_id?}} →
//   ActivityHeatmapPoint[{date,count,correct_count,level}]
// - 掌握度: qbank_get_stats {examId} → QuestionBankStats(correct_rate /
//   mastered_count / review_count)；mastery_get_overview {limit?} →
//   MasteryOverviewSummary{conceptCount,weakCount,avgScore,weakest[]}
// - 趋势: qbank_get_learning_trend {request:{start_date,end_date}} →
//   LearningTrendPoint[{date,attempt_count,correct_count,correct_rate}]
// - 打卡: qbank_get_check_in_calendar {request:{year,month}} → CheckInCalendar
//
// 说明：上游 insights/api.ts 的 InsightCard 是「洞察卡片 CRUD」语义（创作型），
// 移动端批次1聚焦统计看板（时长/频次/掌握度），Insight 卡片 CRUD 留待批次2。
