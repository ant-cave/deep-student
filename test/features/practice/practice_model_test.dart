// practice_model_test.dart — 题库协议解析单测（数据样例出自 L14-qbank 契约）
import 'package:flutter_test/flutter_test.dart';
import 'package:ds_flutter_client/features/practice/practice_model.dart';

void main() {
  group('QQuestion 解析', () {
    test('完整 Question 契约字段', () {
      final q = QQuestion.fromJson({
        'id': 'q1',
        'exam_id': 'e1',
        'content': '1+1=?',
        'question_type': 'single_choice',
        'options': [
          {'key': 'A', 'content': '2'},
          {'key': 'B', 'content': '3'},
        ],
        'answer': 'A',
        'explanation': '加法',
        'difficulty': 'easy',
        'status': 'new',
        'attempt_count': 3,
        'correct_count': 2,
        'is_correct': false,
        'tags': ['math'],
      });
      expect(q.id, 'q1');
      expect(q.examId, 'e1');
      expect(q.isChoice, isTrue);
      expect(q.options.length, 2);
      expect(q.options[0].key, 'A');
      expect(q.options[0].content, '2');
      expect(q.answer, 'A');
      expect(q.questionType, 'single_choice');
      expect(q.status, 'new');
      expect(q.attemptCount, 3);
      expect(q.correctCount, 2);
      expect(q.isCorrect, isFalse);
    });

    test('非选择题 options=null', () {
      final q = QQuestion.fromJson({
        'id': 'q2',
        'exam_id': 'e1',
        'content': '简述什么是光合作用',
        'question_type': 'short_answer',
        'options': null,
        'answer': null,
      });
      expect(q.isChoice, isFalse);
      expect(q.options, isEmpty);
      expect(q.answer, isNull);
    });

    test('缺省字段兜底', () {
      final q = QQuestion.fromJson({'id': 'q3'});
      expect(q.id, 'q3');
      expect(q.examId, '');
      expect(q.status, 'new');
      expect(q.attemptCount, 0);
      expect(q.questionType, 'other');
    });
  });

  group('QuestionListResult 解析', () {
    test('契约结构 questions/total/has_more', () {
      final r = QuestionListResult.fromJson({
        'questions': [
          {'id': 'a', 'exam_id': 'e', 'content': 'x', 'question_type': 'other'},
          {'id': 'b', 'exam_id': 'e', 'content': 'y', 'question_type': 'other'},
        ],
        'total': 2,
        'page': 1,
        'page_size': 100,
        'has_more': false,
      });
      expect(r.questions.length, 2);
      expect(r.total, 2);
      expect(r.hasMore, isFalse);
    });

    test('JSON 字符串二次解析（result body.kind=json 的 data）', () {
      final r = parseQuestionList(
          '{"questions":[{"id":"z","exam_id":"e","content":"c","question_type":"other"}],"total":1,"has_more":true}');
      expect(r, isNotNull);
      expect(r!.questions.single.id, 'z');
      expect(r.hasMore, isTrue);
    });

    test('非法输入返回 null / 空表', () {
      expect(parseQuestionList(null), isNull);
      expect(parseQuestionList('not-json'), isNull);
      expect(parseQuestionList(42), isNull);
    });
  });

  group('SubmitAnswerResult 判分解析', () {
    test('契约字段 is_correct/correct_answer/updated_question', () {
      final r = SubmitAnswerResult.fromJson({
        'is_correct': false,
        'correct_answer': 'A',
        'needs_manual_grading': false,
        'message': '答错了',
        'submission_id': 's1',
        'updated_question': {
          'id': 'q1',
          'exam_id': 'e1',
          'content': '1+1=?',
          'question_type': 'single_choice',
          'options': [
            {'key': 'A', 'content': '2'}
          ],
          'answer': 'A',
          'status': 'in_progress',
          'attempt_count': 1,
          'correct_count': 0,
        },
        'updated_stats': {
          'exam_id': 'e1',
          'total_count': 5,
          'new_count': 3,
          'in_progress_count': 2,
          'mastered_count': 0,
          'review_count': 0,
          'total_attempts': 10,
          'total_correct': 7,
          'correct_rate': 0.7,
          'updated_at': '2026-12-05T00:00:00Z',
        },
      });
      expect(r.isCorrect, isFalse);
      expect(r.correctAnswer, 'A');
      expect(r.submissionId, 's1');
      expect(r.updatedQuestion.id, 'q1');
      expect(r.updatedQuestion.status, 'in_progress');
    });

    test('needs_manual_grading=true（简答题待人工判分）', () {
      final r = parseSubmitAnswer({
        'is_correct': null,
        'correct_answer': null,
        'needs_manual_grading': true,
        'message': '已提交，等待判分',
        'submission_id': 's2',
      });
      expect(r, isNotNull);
      expect(r!.needsManualGrading, isTrue);
      expect(r.isCorrect, isNull);
    });
  });

  group('本地判分 normalizeAnswer / localJudgeChoice', () {
    test('单选规范化', () {
      expect(normalizeAnswer(' a '), 'A');
      expect(normalizeAnswer('B'), 'B');
    });
    test('多选逗号乱序归一', () {
      expect(normalizeAnswer('C,A'), 'A,C');
      expect(normalizeAnswer('a，c'), 'A,C');
      expect(normalizeAnswer('A+B'), 'A,B');
    });
    test('单选题判分', () {
      final q = QQuestion.fromJson({
        'id': 'q1',
        'exam_id': 'e',
        'content': 'c',
        'question_type': 'single_choice',
        'options': [
          {'key': 'A', 'content': '2'},
          {'key': 'B', 'content': '3'},
        ],
        'answer': 'B',
      });
      expect(localJudgeChoice(q, 'b'), isTrue);
      expect(localJudgeChoice(q, 'A'), isFalse);
    });
    test('多选题乱序判分正确', () {
      final q = QQuestion.fromJson({
        'id': 'q2',
        'exam_id': 'e',
        'content': 'c',
        'question_type': 'multiple_choice',
        'options': [
          {'key': 'A', 'content': '1'},
          {'key': 'B', 'content': '2'},
          {'key': 'C', 'content': '3'},
        ],
        'answer': 'A,C',
      });
      expect(localJudgeChoice(q, 'C,A'), isTrue);
      expect(localJudgeChoice(q, 'A,B'), isFalse);
    });
    test('非选择题返回 null（走 Host 判分）', () {
      final q = QQuestion.fromJson({
        'id': 'q3',
        'exam_id': 'e',
        'content': '简答',
        'question_type': 'short_answer',
      });
      expect(localJudgeChoice(q, '任意'), isNull);
    });
  });

  group('QBankStats 解析', () {
    test('契约字段 + correct_rate 数值', () {
      final s = parseStats({
        'exam_id': 'e1',
        'total_count': 100,
        'new_count': 60,
        'in_progress_count': 20,
        'mastered_count': 15,
        'review_count': 5,
        'total_attempts': 200,
        'total_correct': 140,
        'correct_rate': 0.7,
        'updated_at': '2026-12-05T00:00:00Z',
      });
      expect(s, isNotNull);
      expect(s!.totalCount, 100);
      expect(s.masteredCount, 15);
      expect(s.correctRate, closeTo(0.7, 1e-9));
    });
    test('null 结果（空题库）', () {
      expect(parseStats(null), isNull);
    });
  });

  group('PracticeSession 状态', () {
    test('答题/判分计数', () {
      final q = QQuestion.fromJson({
        'id': 'q1',
        'exam_id': 'e',
        'content': 'c',
        'question_type': 'single_choice',
        'options': [
          {'key': 'A', 'content': '1'}
        ],
        'answer': 'A',
      });
      final s = PracticeSession([q, q]);
      s.setAnswer('q1', 'A');
      s.results['q1'] = SubmitAnswerResult(
        isCorrect: true,
        correctAnswer: 'A',
        needsManualGrading: false,
        message: '',
        submissionId: 's',
        updatedQuestion: q,
      );
      expect(s.answeredCount, 1);
      expect(s.correctCount, 1);
      expect(s.wrongCount, 0);
      expect(s.elapsed.inSeconds, greaterThanOrEqualTo(0));
    });
  });

  test('decodeNewQuestionId', () {
    expect(decodeNewQuestionId({'id': 'abc'}), 'abc');
    expect(decodeNewQuestionId('{"id":"xyz"}'), 'xyz');
    expect(decodeNewQuestionId('junk'), isNull);
    expect(decodeNewQuestionId(null), isNull);
  });
}
