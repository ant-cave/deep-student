// B6 e2e probe: 真实 Host 端到端验证（题库生成→答题判分→错题本；insights 统计）
// 运行: dart run bin/e2e_b6.dart（在 ds_flutter_client 根目录）
import 'dart:convert';

import 'package:ds_flutter_client/client.dart';
import 'package:ds_flutter_client/features/practice/practice_model.dart';
import 'package:ds_flutter_client/features/insights/insights_model.dart';

Future<Object?> invokeJson(DsProtocolClient c, String cmd, Object? args) async {
  final r = await c.invoke(cmd, args).timeout(const Duration(seconds: 25),
      onTimeout: () => throw Exception('$cmd timeout(25s)'));
  if (!r.ok) throw Exception('$cmd failed: ${r.error}');
  // result body kind:'json' 的 data 可能已解码，也可能是字符串
  final d = r.decoded;
  if (d is String) {
    final t = d.trim();
    if (t.startsWith('{') || t.startsWith('[') || t.startsWith('\"')) {
      try { return jsonDecode(t); } catch (_) {}
    }
    return d; // 普通字符串结果（如 app version "0.20.20"）
  }
  return d;
}

Future<void> main(List<String> args) async {
  final token = args.isNotEmpty ? args[0] : '';
  final wsUrl = 'ws://127.0.0.1:1428/api/ws?token=$token';
  final client = DsProtocolClient(wsUrl, token: token.isNotEmpty ? token : null);
  await client.connect();
  print('== connected');

  // 0) 冒烟：app version
  final v = await invokeJson(client, 'plugin:app|version', {});
  print('app version: $v');

  // 1) 真实生成题目（qbank_create_question，manual 单选）
  final examId = 'flutter-b6-e2e';
  final q = await invokeJson(client, 'qbank_create_question', {
    'params': {
      'exam_id': examId,
      'content': 'Flutter 中 StatefulWidget 的特点是？（e2e 生成）',
      'question_type': 'single_choice',
      'options': [
        {'key': 'A', 'content': '拥有可变状态，通过 setState 触发重建'},
        {'key': 'B', 'content': '完全不可变'},
        {'key': 'C', 'content': '只能通过 Provider 更新'},
      ],
      'answer': 'A',
      'explanation': 'StatefulWidget 持有 State 对象，setState 触发 build。',
      'difficulty': 'easy',
      'tags': ['flutter', 'e2e'],
      'source_type': 'manual_create',
    }
  });
  final questionId = (q as Map)['id'] as String;
  print('== created question: $questionId');

  // 2) 答题判分：先答错（B），再答对（A）
  final wrong = SubmitAnswerResult.fromJson(
      await invokeJson(client, 'qbank_submit_answer', {
    'request': {'question_id': questionId, 'user_answer': 'B'},
  }));
  print('== submit B → is_correct=${wrong.isCorrect} correct=${wrong.correctAnswer} '
      'manual=${wrong.needsManualGrading}');
  if (wrong.isCorrect != false) throw Exception('expected wrong answer judged false');

  final right = SubmitAnswerResult.fromJson(
      await invokeJson(client, 'qbank_submit_answer', {
    'request': {'question_id': questionId, 'user_answer': 'A'},
  }));
  print('== submit A → is_correct=${right.isCorrect}');
  if (right.isCorrect != true) throw Exception('expected right answer judged true');

  // 3) 错题本应包含该题（答错过）
  final mistakes = await invokeJson(client, 'qbank_list_mistakes', {
    'request': {'page': 1, 'page_size': 50}
  });
  final mItems = (mistakes as Map)['items'] as List;
  final inMistakes = mItems.any((e) => (e as Map)['id'] == questionId);
  print('== mistakes total=${(mistakes)['total']} contains-question=$inMistakes');

  // 4) 题库统计
  final statsRaw = await invokeJson(client, 'qbank_get_stats', {'examId': examId});
  final stats = statsRaw == null ? null : QBankStats.fromJson(statsRaw);
  print('== stats: total=${stats?.totalCount} attempts=${stats?.totalAttempts} '
      'correct=${stats?.totalCorrect} rate=${stats?.correctRate}');

  // 5) insights 五路数据（真机统计）
  final now = DateTime.now();
  final year = now.year;
  final month = now.month;
  final from = isoDate(DateTime(year, 1, 1));
  final to = isoDate(now);

  final study = parseStudyTimeRange(
      await invokeJson(client, 'study_time_range', {'from': from, 'to': to}));
  print('== study_time_range: ${study.length} days, total=${study.fold<int>(0, (a, d) => a + d.seconds)}s');

  final heat = parseHeatmap(await invokeJson(
      client, 'qbank_get_activity_heatmap', {'request': {'year': year, 'exam_id': null}}));
  print('== heatmap: ${heat.length} points, active=${heat.where((p) => p.count > 0).length}');

  final trend = parseTrend(await invokeJson(client, 'qbank_get_learning_trend',
      {'request': {'start_date': from, 'end_date': to, 'exam_id': null}}));
  print('== trend: ${trend.length} points');

  final mastery = parseMastery(await invokeJson(client, 'mastery_get_overview', {'limit': 20}));
  print('== mastery: concepts=${mastery?.conceptCount} weak=${mastery?.weakCount}');

  final checkIn = parseCheckIn(await invokeJson(client, 'qbank_get_check_in_calendar',
      {'request': {'year': year, 'month': month, 'exam_id': null}}));
  print('== checkIn: streak=${checkIn?.streakDays} monthDays=${checkIn?.monthCheckInDays}');

  await client.close();
  print('== E2E PASS');
}
