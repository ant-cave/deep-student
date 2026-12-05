// practice_model.dart — 题库练习数据模型 + 协议解析
// 协议出处: contracts/ipc/generated/L14-qbank.ts（上游只读精读）
import 'dart:convert';

/// QuestionType 枚举值域：dstu_core__models__QuestionType（L14 契约）
const kQuestionTypes = [
  'single_choice', 'multiple_choice', 'indefinite_choice', 'fill_blank',
  'short_answer', 'essay', 'calculation', 'proof', 'true_false',
  'matching', 'ordering', 'numeric', 'other',
];

/// QuestionStatus 值域：dstu_core__models__QuestionStatus
const kQuestionStatuses = ['new', 'in_progress', 'mastered', 'review'];

class QOption {
  final String key;
  final String content;
  QOption({required this.key, required this.content});

  factory QOption.fromJson(Object? j) {
    final m = (j as Map).cast<String, Object?>();
    return QOption(key: (m['key'] ?? '') as String, content: (m['content'] ?? '') as String);
  }
  Map<String, Object?> toJson() => {'key': key, 'content': content};
}

class QQuestion {
  final String id;
  final String examId;
  final String content;
  final List<QOption> options; // 空 = 非选择题
  final String? answer;
  final String? explanation;
  final String questionType;
  final String? difficulty;
  final String status;
  final bool? isCorrect;
  final int attemptCount;
  final int correctCount;

  QQuestion({
    required this.id,
    required this.examId,
    required this.content,
    this.options = const [],
    this.answer,
    this.explanation,
    required this.questionType,
    this.difficulty,
    this.status = 'new',
    this.isCorrect,
    this.attemptCount = 0,
    this.correctCount = 0,
  });

  bool get isChoice => options.isNotEmpty;

  factory QQuestion.fromJson(Object? j) {
    final m = (j as Map?)?.cast<String, Object?>() ?? const {};
    final optsRaw = m['options'];
    final opts = optsRaw is List
        ? optsRaw.whereType<Map>().map((o) => QOption.fromJson(o)).toList()
        : <QOption>[];
    return QQuestion(
      id: (m['id'] ?? '') as String,
      examId: (m['exam_id'] ?? '') as String,
      content: (m['content'] ?? '') as String,
      options: opts,
      answer: m['answer'] as String?,
      explanation: m['explanation'] as String?,
      questionType: (m['question_type'] ?? 'other') as String,
      difficulty: m['difficulty'] as String?,
      status: (m['status'] ?? 'new') as String,
      isCorrect: m['is_correct'] as bool?,
      attemptCount: (m['attempt_count'] ?? 0) as int,
      correctCount: (m['correct_count'] ?? 0) as int,
    );
  }
}

class QuestionListResult {
  final List<QQuestion> questions;
  final int total;
  final bool hasMore;
  QuestionListResult({required this.questions, required this.total, required this.hasMore});

  factory QuestionListResult.fromJson(Object? j) {
    final m = (j as Map?)?.cast<String, Object?>() ?? const {};
    final qs = m['questions'];
    return QuestionListResult(
      questions: qs is List
          ? qs.map((q) => QQuestion.fromJson(q)).toList()
          : <QQuestion>[],
      total: (m['total'] ?? 0) as int,
      hasMore: (m['has_more'] ?? false) as bool,
    );
  }
}

/// qbank_submit_answer 结果（判分核心）
class SubmitAnswerResult {
  final bool? isCorrect;
  final String? correctAnswer;
  final bool needsManualGrading;
  final String message;
  final String submissionId;
  final QQuestion updatedQuestion;
  SubmitAnswerResult({
    required this.isCorrect,
    required this.correctAnswer,
    required this.needsManualGrading,
    required this.message,
    required this.submissionId,
    required this.updatedQuestion,
  });

  factory SubmitAnswerResult.fromJson(Object? j) {
    final m = (j as Map?)?.cast<String, Object?>() ?? const {};
    return SubmitAnswerResult(
      isCorrect: m['is_correct'] as bool?,
      correctAnswer: m['correct_answer'] as String?,
      needsManualGrading: (m['needs_manual_grading'] ?? false) as bool,
      message: (m['message'] ?? '') as String,
      submissionId: (m['submission_id'] ?? '') as String,
      updatedQuestion:
          QQuestion.fromJson(m['updated_question']),
    );
  }
}

/// QuestionBankStats（掌握度统计）
class QBankStats {
  final int totalCount;
  final int newCount;
  final int inProgressCount;
  final int masteredCount;
  final int reviewCount;
  final int totalAttempts;
  final int totalCorrect;
  final double correctRate;
  QBankStats({
    required this.totalCount,
    required this.newCount,
    required this.inProgressCount,
    required this.masteredCount,
    required this.reviewCount,
    required this.totalAttempts,
    required this.totalCorrect,
    required this.correctRate,
  });

  factory QBankStats.fromJson(Object? j) {
    final m = (j as Map?)?.cast<String, Object?>() ?? const {};
    return QBankStats(
      totalCount: (m['total_count'] ?? 0) as int,
      newCount: (m['new_count'] ?? 0) as int,
      inProgressCount: (m['in_progress_count'] ?? 0) as int,
      masteredCount: (m['mastered_count'] ?? 0) as int,
      reviewCount: (m['review_count'] ?? 0) as int,
      totalAttempts: (m['total_attempts'] ?? 0) as int,
      totalCorrect: (m['total_correct'] ?? 0) as int,
      correctRate: ((m['correct_rate'] ?? 0) as num).toDouble(),
    );
  }
}

/// 本地判分预判（选择题）：答案规范化比较，多选用逗号排序。
/// 仅做 UI 即时反馈，最终以 Host SubmitAnswerResult.is_correct 为准。
String normalizeAnswer(String raw) {
  final t = raw.trim().toUpperCase().replaceAll(' ', '');
  if (t.contains(',') || t.contains('，') || t.contains('+')) {
    final parts = t
        .split(RegExp(r'[,，+]'))
        .where((s) => s.isNotEmpty)
        .toList()
      ..sort();
    return parts.join(',');
  }
  return t;
}

bool? localJudgeChoice(QQuestion q, String userAnswer) {
  if (!q.isChoice || q.answer == null) return null;
  return normalizeAnswer(userAnswer) == normalizeAnswer(q.answer!);
}

/// PracticeSession —— 客户端练习会话（轻量；上游 PracticeDraft 为可选增强）
class PracticeSession {
  final List<QQuestion> questions;
  final Map<String, String> answers = {};
  final Map<String, SubmitAnswerResult> results = {};
  int currentIndex = 0;
  DateTime? startedAt;
  PracticeSession(this.questions) : startedAt = DateTime.now();

  int get answeredCount => answers.length;
  int get correctCount => results.values.where((r) => r.isCorrect == true).length;
  int get wrongCount => results.values.where((r) => r.isCorrect == false).length;
  Duration get elapsed =>
      DateTime.now().difference(startedAt ?? DateTime.now());

  void setAnswer(String questionId, String answer) {
    answers[questionId] = answer;
  }
}

/// ---- 解析辅助（供 UI + 测试复用）----

QuestionListResult? parseQuestionList(Object? decoded) {
  if (decoded == null) return null;
  if (decoded is Map) return QuestionListResult.fromJson(decoded);
  if (decoded is String) {
    try {
      return QuestionListResult.fromJson(jsonDecode(decoded));
    } catch (_) {
      return null;
    }
  }
  return null;
}

SubmitAnswerResult? parseSubmitAnswer(Object? decoded) {
  if (decoded is Map) return SubmitAnswerResult.fromJson(decoded);
  if (decoded is String) {
    try {
      return SubmitAnswerResult.fromJson(jsonDecode(decoded));
    } catch (_) {
      return null;
    }
  }
  return null;
}

QBankStats? parseStats(Object? decoded) {
  if (decoded is Map) return QBankStats.fromJson(decoded);
  if (decoded is String) {
    try {
      return QBankStats.fromJson(jsonDecode(decoded));
    } catch (_) {
      return null;
    }
  }
  return null;
}

String? decodeNewQuestionId(Object? decoded) {
  if (decoded is Map && decoded['id'] is String) return decoded['id'] as String;
  if (decoded is String) {
    try {
      final m = jsonDecode(decoded);
      if (m is Map && m['id'] is String) return m['id'] as String;
    } catch (_) {}
  }
  return null;
}
