// practice_page.dart — 题库练习页（列表 / 练习模式 / 判分 / 错题本）
// UI 结构对齐上游 learning-hub exam 视图的移动形态；数据全部来自 Host 协议。
import 'package:flutter/material.dart';

import '../../protocol.dart';
import 'practice_model.dart';

enum PracticeTab { bank, practice, mistakes }

class PracticePage extends StatefulWidget {
  final DsProtocolClient? client;
  const PracticePage({super.key, this.client});

  @override
  State<PracticePage> createState() => _PracticePageState();
}

class _PracticePageState extends State<PracticePage> {
  PracticeTab _tab = PracticeTab.bank;
  bool _loading = false;
  String? _error;
  List<QQuestion> _questions = const [];
  List<QQuestion> _mistakes = const [];
  QBankStats? _stats;
  PracticeSession? _session;
  final _examIdCtrl = TextEditingController();
  String _examId = '';

  @override
  void initState() {
    super.initState();
    _examIdCtrl.text = '';
    _loadBank();
  }

  @override
  void dispose() {
    _examIdCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadBank() async {
    final client = widget.client;
    if (client == null) {
      setState(() => _error = '未连接 Host');
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    // 先按空 exam_id 拉全库；失败则要求用户输入 examId
    final res = await client.invoke('qbank_list_questions', {
      'request': {
        'exam_id': _examId,
        'page': 1,
        'page_size': 100,
      }
    });
    if (!mounted) return;
    final parsed = res.ok ? parseQuestionList(res.decoded) : null;
    if (parsed != null) {
      setState(() {
        _questions = parsed.questions;
        _loading = false;
      });
      await _loadStats();
      return;
    }
    setState(() {
      _error = res.error ?? '题目加载失败';
      _loading = false;
    });
  }

  Future<void> _loadStats() async {
    final client = widget.client;
    if (client == null || _examId.isEmpty) return;
    final res = await client.invoke('qbank_get_stats', {'examId': _examId});
    if (!mounted) return;
    if (res.ok) setState(() => _stats = parseStats(res.decoded));
  }

  Future<void> _loadMistakes() async {
    final client = widget.client;
    if (client == null) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    final res = await client.invoke('qbank_list_mistakes', {
      'request': {'page': 1, 'page_size': 100}
    });
    if (!mounted) return;
    if (res.ok && res.decoded is Map) {
      final m = (res.decoded as Map).cast<String, Object?>();
      final items = m['items'];
      setState(() {
        _mistakes = items is List
            ? items.map((q) => QQuestion.fromJson(q)).toList()
            : <QQuestion>[];
        _loading = false;
      });
    } else {
      setState(() {
        _error = res.error ?? '错题加载失败';
        _loading = false;
      });
    }
  }

  /// 真实生成题目：qbank_create_question（单选示例，答案 A）
  Future<void> _createDemoQuestion() async {
    final client = widget.client;
    if (client == null) return;
    setState(() => _loading = true);
    final examId = _examId.isEmpty ? 'default' : _examId;
    final res = await client.invoke('qbank_create_question', {
      'params': {
        'exam_id': examId,
        'content': '1 + 1 = ?',
        'question_type': 'single_choice',
        'options': [
          {'key': 'A', 'content': '2'},
          {'key': 'B', 'content': '3'},
          {'key': 'C', 'content': '11'},
        ],
        'answer': 'A',
        'explanation': '加法：1+1=2',
        'difficulty': 'easy',
        'tags': ['demo', 'math'],
        'source_type': 'manual',
      }
    });
    if (!mounted) return;
    if (res.ok) {
      final id = decodeNewQuestionId(res.decoded);
      if (id != null && _examId.isEmpty) {
        setState(() => _examId = examId);
      }
      await _loadBank();
    } else {
      setState(() {
        _error = res.error ?? '生成题目失败';
        _loading = false;
      });
    }
  }

  void _startPractice([List<QQuestion>? preset]) {
    final qs = preset ?? _questions;
    if (qs.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('题库为空，先生成题目')));
      return;
    }
    setState(() {
      _session = PracticeSession(List.of(qs));
      _tab = PracticeTab.practice;
    });
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('题库练习'),
          bottom: TabBar(
            controller: null,
            tabs: const [
              Tab(text: '题库'),
              Tab(text: '练习'),
              Tab(text: '错题本'),
            ],
            onTap: (i) {
              setState(() {
                _tab = PracticeTab.values[i];
                if (_tab == PracticeTab.mistakes && _mistakes.isEmpty) {
                  _loadMistakes();
                }
              });
            },
          ),
        ),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : Column(children: [
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.all(8),
                    child: Text(_error!,
                        style: const TextStyle(color: Colors.red)),
                  ),
                Expanded(child: _buildBody()),
              ]),
        floatingActionButton: _tab == PracticeTab.bank
            ? FloatingActionButton.extended(
                onPressed: _createDemoQuestion,
                label: const Text('生成题目'),
                icon: const Icon(Icons.add),
              )
            : null,
      ),
    );
  }

  Widget _buildBody() {
    switch (_tab) {
      case PracticeTab.bank:
        return _buildBankList();
      case PracticeTab.practice:
        final s = _session;
        if (s == null) return _buildPracticeIdle();
        return _buildPracticeSession(s);
      case PracticeTab.mistakes:
        return _buildMistakes();
    }
  }

  Widget _buildBankList() {
    return Column(children: [
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Row(children: [
          Expanded(
            child: TextField(
              controller: _examIdCtrl,
              decoration: const InputDecoration(
                hintText: 'examId（留空=全库）',
                isDense: true,
                border: OutlineInputBorder(),
              ),
              onSubmitted: (v) {
                setState(() => _examId = v.trim());
                _loadBank();
              },
            ),
          ),
          const SizedBox(width: 8),
          TextButton(onPressed: _loadBank, child: const Text('刷新')),
          TextButton(
              onPressed: () => _startPractice(), child: const Text('开始练习')),
        ]),
      ),
      if (_stats != null)
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _statChip('总题数', '${_stats!.totalCount}'),
              _statChip('已掌握', '${_stats!.masteredCount}'),
              _statChip('正确率', '${(_stats!.correctRate * 100).toStringAsFixed(0)}%'),
            ],
          ),
        ),
      Expanded(
        child: ListView.separated(
          itemCount: _questions.length,
          separatorBuilder: (_, __) => const Divider(height: 1),
          itemBuilder: (_, i) {
            final q = _questions[i];
            return ListTile(
              dense: true,
              leading: Icon(
                q.isCorrect == true
                    ? Icons.check_circle
                    : q.isCorrect == false
                        ? Icons.error
                        : q.status == 'mastered'
                            ? Icons.verified
                            : Icons.help_outline,
                color: q.isCorrect == true
                    ? Colors.green
                    : q.isCorrect == false
                        ? Colors.red
                        : null,
              ),
              title: Text(q.content, maxLines: 2, overflow: TextOverflow.ellipsis),
              subtitle: Text('${q.questionType} · ${q.difficulty ?? '-'} · '
                  '${q.attemptCount}次/${q.correctCount}对'),
            );
          },
        ),
      ),
    ]);
  }

  Widget _statChip(String label, String value) => Column(children: [
        Text(value, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        Text(label, style: const TextStyle(fontSize: 11)),
      ]);

  Widget _buildPracticeIdle() => const Center(child: Text('从「题库」页开始练习'));

  Widget _buildPracticeSession(PracticeSession s) {
    if (s.questions.isEmpty) return _buildPracticeIdle();
    if (s.currentIndex >= s.questions.length) return _buildResultSummary(s);
    final q = s.questions[s.currentIndex];
    final controller = TextEditingController(
        text: s.answers[q.id] ?? '');
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('第 ${s.currentIndex + 1}/${s.questions.length} 题 · ${q.questionType}',
            style: Theme.of(context).textTheme.labelSmall),
        const SizedBox(height: 8),
        Text(q.content, style: Theme.of(context).textTheme.titleMedium),
        const Spacer(),
        if (q.isChoice) ...[
          ...q.options.map((o) => Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: OutlinedButton(
                  onPressed: () => _submitAnswer(s, q, o.key),
                  child: Align(alignment: Alignment.centerLeft, child: Text('${o.key}. ${o.content}')),
                ),
              )),
        ] else ...[
          TextField(
            controller: controller,
            decoration: const InputDecoration(
                hintText: '输入答案', border: OutlineInputBorder()),
            onSubmitted: (v) => _submitAnswer(s, q, v),
          ),
          const SizedBox(height: 8),
          FilledButton(
            onPressed: () => _submitAnswer(s, q, controller.text),
            child: const Text('提交判分'),
          ),
        ],
        TextButton(
          onPressed: () => setState(() => s.currentIndex++),
          child: const Text('跳过'),
        ),
      ]),
    );
  }

  Future<void> _submitAnswer(
      PracticeSession s, QQuestion q, String answer) async {
    final client = widget.client;
    if (client == null) return;
    s.setAnswer(q.id, answer);
    final res = await client.invoke('qbank_submit_answer',
        {'request': {'question_id': q.id, 'user_answer': answer}});
    if (!mounted) return;
    SubmitAnswerResult? r = res.ok ? parseSubmitAnswer(res.decoded) : null;
    if (r == null) {
      // 离线兜底：选择题本地判分
      final local = localJudgeChoice(q, answer);
      if (local != null) {
        r = SubmitAnswerResult(
            isCorrect: local,
            correctAnswer: q.answer,
            needsManualGrading: false,
            message: '本地判分（Host 不可达）',
            submissionId: '',
            updatedQuestion: q);
      }
    }
    if (r != null) {
      final result = r;
      setState(() {
        s.results[q.id] = result;
        s.currentIndex++;
      });
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        duration: const Duration(seconds: 2),
        content: Text(r.isCorrect == true
            ? '✅ 答对了'
            : r.needsManualGrading
                ? '⏳ 待人工判分'
                : '❌ 答错，正确答案：${r.correctAnswer ?? "-"}'),
      ));
    } else {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(res.error ?? '提交失败')));
    }
  }

  Widget _buildResultSummary(PracticeSession s) {
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        const Text('练习完成', style: TextStyle(fontSize: 24)),
        const SizedBox(height: 16),
        Text('共 ${s.questions.length} 题 · 已答 ${s.answeredCount} · '
            '对 ${s.correctCount} · 错 ${s.wrongCount}'),
        Text('用时 ${s.elapsed.inSeconds} 秒'),
        const SizedBox(height: 24),
        FilledButton(
          onPressed: () => setState(() {
            _session = null;
            _tab = PracticeTab.bank;
          }),
          child: const Text('返回题库'),
        ),
      ]),
    );
  }

  Widget _buildMistakes() {
    if (_mistakes.isEmpty) {
      return const Center(child: Text('暂无错题（is_correct=false 的题会自动入本）'));
    }
    return ListView.separated(
      itemCount: _mistakes.length,
      separatorBuilder: (_, __) => const Divider(height: 1),
      itemBuilder: (_, i) {
        final q = _mistakes[i];
        return ListTile(
          dense: true,
          leading: const Icon(Icons.error_outline, color: Colors.red),
          title: Text(q.content, maxLines: 2, overflow: TextOverflow.ellipsis),
          subtitle: Text('正确答案：${q.answer ?? "-"}'
              '${q.explanation != null ? " · $q.explanation" : ""}'),
          trailing: TextButton(
              onPressed: () => _startPractice([q]), child: const Text('重练')),
        );
      },
    );
  }
}
