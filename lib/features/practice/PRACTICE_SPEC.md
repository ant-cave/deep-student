// PRACTICE_SPEC — DeepStudent Flutter B6 批次1：题库练习模块
// 上游出处（/root/deep-student 只读精读）：
// - 协议命令契约: contracts/ipc/L14-qbank.json（lane L14-qbank）
// - 类型定义: contracts/ipc/generated/L14-qbank.ts
// - 练习流使用: src/features/learning-hub/apps/views/exam/useExamQbankControlBridge.ts
//   （practiceMode / gradingMode / 练习-判分-错题 handoff 流）
// - WebUI 传输层: web/shared/wire.ts + web/server/gateway.ts（统一 invoke/result 帧）
//
// 命令映射（camelCase 参数键，与上游 tauriInvoke 一致）：
// - qbank_list_questions {request:{exam_id, filters?, page?, page_size?}} → QuestionListResult
// - qbank_create_question {params:CreateQuestionParams} → Question（真实生成题目入口）
// - qbank_submit_answer {request:{question_id, user_answer}} → SubmitAnswerResult
//   （判分：is_correct + correct_answer + updated_question + updated_stats）
// - qbank_list_mistakes {request:{filters?, page?, page_size?}} → MistakeListResult（错题本）
// - qbank_get_stats {examId} → QuestionBankStats | null（掌握度/正确率）
// - qbank_get_learning_trend {request:{start_date, end_date, exam_id?}} → LearningTrendPoint[]
//
// 关键类型（generated/L14-qbank.ts）：
// Question{id, exam_id, content, options[{key,content}]|null, answer, explanation,
//   question_type(simple_choice|multiple_choice|fill_blank|...13种), difficulty,
//   status(new|in_progress|mastered|review), is_correct, attempt_count, correct_count}
// SubmitAnswerResult{is_correct, correct_answer, needs_manual_grading, message,
//   updated_question, updated_stats, submission_id}
// QuestionBankStats{total_count,new_count,in_progress_count,mastered_count,review_count,
//   total_attempts,total_correct,correct_rate,updated_at}
//
// Flutter 侧：exam_id 目前取「默认题库」——上游 WebUI 的考试维度在 Flutter 端
// 未建 exam 列表页（B6 范围外），先用 qbank_list_questions 按 exam_id='' 拉全库，
// 失败再退化到设置里输入 examId。此缺口见交付报告。

/// 判分口径（对齐上游 SubmitAnswerResult）：
/// 选择题：客户端可本地预判（user_answer 与 answer 完全一致），最终以 Host
/// 返回 is_correct 为准；needs_manual_grading=true 时标记「待人工判分」。
/// 错题入列：is_correct == false 的题进错题本（qbank_list_mistakes 拉取）。
