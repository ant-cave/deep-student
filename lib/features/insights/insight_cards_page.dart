// insight_cards_page.dart — 洞察卡片 CRUD 页
// 上游出处: src/features/insights/（卡片列表 + 确认/纠正/反馈）
// 协议: L15-review-analytics.json insight_*（见 insight_cards.dart 头注释）
import 'package:flutter/material.dart';

import '../../protocol.dart';
import 'insight_cards.dart';

class InsightCardsPage extends StatefulWidget {
  final DsProtocolClient? client;
  const InsightCardsPage({super.key, this.client});

  @override
  State<InsightCardsPage> createState() => _InsightCardsPageState();
}

class _InsightCardsPageState extends State<InsightCardsPage> {
  bool _loading = false;
  String? _error;
  List<InsightCard> _cards = [];
  String _statusFilter = 'active';
  InsightCard? _detail;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final c = widget.client;
    if (c == null) {
      setState(() => _error = '未连接 Host');
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    final res = await c.invoke('insight_list', {
      if (_statusFilter != 'all') 'status': _statusFilter,
      'limit': 100,
    });
    if (!mounted) return;
    setState(() {
      _loading = false;
      if (res.ok) {
        _cards = parseInsightCards(res.decoded);
        _error = null;
      } else {
        _error = res.error ?? '加载失败';
        _cards = [];
      }
    });
  }

  Future<void> _confirm(InsightCard card) async {
    final res = await widget.client!.invoke('insight_confirm', {'insightId': card.id});
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(res.ok ? '已确认洞察' : '确认失败：${res.error}')));
    if (res.ok) {
      setState(() => _detail = null);
      _load();
    }
  }

  Future<void> _correct(InsightCard card) async {
    final edits = await showModalBottomSheet<Map<String, Object?>>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _CorrectSheet(card: card),
    );
    if (edits == null || edits.isEmpty) return;
    final res = await widget.client!
        .invoke('insight_correct', {'insightId': card.id, 'input': edits});
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(res.ok ? '已纠正洞察' : '纠正失败：${res.error}')));
    if (res.ok) {
      setState(() => _detail = null);
      _load();
    }
  }

  Future<void> _delete(InsightCard card) async {
    final res = await widget.client!.invoke('insight_delete', {'insightId': card.id});
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(res.ok ? '已删除' : '删除失败：${res.error}')));
    if (res.ok) {
      setState(() => _detail = null);
      _load();
    }
  }

  Future<void> _feedback(InsightCard card, String feedback) async {
    final res = await widget.client!.invoke('insight_record_feedback',
        {'insightId': card.id, 'feedback': feedback});
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(res.ok ? '反馈已记录：$feedback' : '反馈失败：${res.error}')));
  }

  Future<void> _runJobs() async {
    final res = await widget.client!.invoke('insight_run_jobs', {'batchSize': 10});
    if (!mounted) return;
    final n = res.ok && res.decoded is int ? res.decoded as int : -1;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(res.ok ? '任务跑完，处理 $n 条' : '任务失败：${res.error}')));
    if (res.ok) _load();
  }

  Future<void> _createDraft() async {
    final input = await showModalBottomSheet<InsightDraftInput>(
      context: context,
      isScrollControlled: true,
      builder: (_) => const _DraftSheet(),
    );
    if (input == null) return;
    final res =
        await widget.client!.invoke('insight_create_draft', {'input': input.toJson()});
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(res.ok ? '草稿已创建' : '创建失败：${res.error}')));
    if (res.ok) _load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('洞察卡片'),
        actions: [
          IconButton(onPressed: _createDraft, icon: const Icon(Icons.add), tooltip: '新建草稿'),
          IconButton(onPressed: _runJobs, icon: const Icon(Icons.play_circle), tooltip: '跑批'),
          IconButton(onPressed: _load, icon: const Icon(Icons.refresh)),
        ],
      ),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(children: [
            const Text('状态:'),
            const SizedBox(width: 8),
            ChoiceChip(
                label: const Text('active'), selected: _statusFilter == 'active',
                onSelected: (_) { setState(() => _statusFilter = 'active'); _load(); }),
            ChoiceChip(
                label: const Text('cold'), selected: _statusFilter == 'cold',
                onSelected: (_) { setState(() => _statusFilter = 'cold'); _load(); }),
            ChoiceChip(
                label: const Text('archived'), selected: _statusFilter == 'archived',
                onSelected: (_) { setState(() => _statusFilter = 'archived'); _load(); }),
            ChoiceChip(
                label: const Text('全部'), selected: _statusFilter == 'all',
                onSelected: (_) { setState(() => _statusFilter = 'all'); _load(); }),
          ]),
        ),
        if (_error != null)
          Padding(
              padding: const EdgeInsets.all(12),
              child: Text('⚠ $_error', style: const TextStyle(color: Colors.red))),
        Expanded(
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : _cards.isEmpty
                  ? const Center(child: Text('暂无洞察卡片'))
                  : ListView.builder(
                      itemCount: _cards.length,
                      itemBuilder: (_, i) {
                        final c = _cards[i];
                        final verified = c.verificationState == 'verified';
                        return Card(
                          margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                          child: ListTile(
                            leading: Icon(
                                verified ? Icons.verified : Icons.help_outline,
                                color: verified ? Colors.green : Colors.grey),
                            title: Text(c.title, overflow: TextOverflow.ellipsis),
                            subtitle: Text(
                                '${_ownershipLabel(c.ownership)} · 回忆${c.recallCount} 展示${c.shownCount} 有用${c.usefulCount}'),
                            onTap: () => setState(
                                () => _detail = _detail?.id == c.id ? null : c),
                          ),
                        );
                      },
                    ),
        ),
        if (_detail != null) _buildDetail(_detail!),
      ]),
    );
  }

  String _ownershipLabel(String o) => switch (o) {
        'self_reported' => '自发',
        'guided' => '引导',
        'ai_draft' => 'AI草稿',
        _ => o,
      };

  Widget _buildDetail(InsightCard c) {
    final r = c.currentRevision;
    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        border: Border(top: BorderSide(color: Theme.of(context).dividerColor)),
      ),
      padding: const EdgeInsets.all(12),
      child: DefaultTextStyle(
        style: Theme.of(context).textTheme.bodySmall!,
        child: SingleChildScrollView(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Row(children: [
              Expanded(child: Text(c.title, style: Theme.of(context).textTheme.titleMedium)),
              IconButton(onPressed: () => setState(() => _detail = null), icon: const Icon(Icons.close)),
            ]),
            if (r != null) ...[
              _section('情境', r.situation),
              _section('卡点', r.stuckPoint),
              _section('转折', r.turningPoint),
              _section('规则', r.rule),
              _section('适用条件', r.validityConditions),
            ] else
              const Text('（该卡片无正文修订）'),
            const SizedBox(height: 8),
            Wrap(spacing: 8, children: [
              FilledButton.tonal(onPressed: () => _confirm(c), child: const Text('确认')),
              FilledButton.tonal(onPressed: () => _correct(c), child: const Text('纠正')),
              FilledButton.tonal(onPressed: () => _feedback(c, 'useful'), child: const Text('有用')),
              FilledButton.tonal(onPressed: () => _feedback(c, 'not_useful'), child: const Text('没用')),
              FilledButton.tonal(
                  style: FilledButton.styleFrom(foregroundColor: Colors.red),
                  onPressed: () => _delete(c),
                  child: const Text('删除')),
            ]),
          ]),
        ),
      ),
    );
  }

  Widget _section(String label, String text) {
    if (text.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text('【$label】$text'),
    );
  }
}

/// 新建草稿表单（InsightDraftInput 全 required 字段）
class _DraftSheet extends StatefulWidget {
  const _DraftSheet();

  @override
  State<_DraftSheet> createState() => _DraftSheetState();
}

class _DraftSheetState extends State<_DraftSheet> {
  final _title = TextEditingController();
  final _situation = TextEditingController();
  final _stuck = TextEditingController();
  final _turning = TextEditingController();
  final _rule = TextEditingController();
  final _validity = TextEditingController();
  String _ownership = 'self_reported';
  bool _saving = false;

  @override
  void dispose() {
    for (final c in [_title, _situation, _stuck, _turning, _rule, _validity]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (_title.text.trim().isEmpty) return;
    setState(() => _saving = true);
    Navigator.of(context).pop(InsightDraftInput(
      title: _title.text.trim(),
      situation: _situation.text.trim(),
      stuckPoint: _stuck.text.trim(),
      turningPoint: _turning.text.trim(),
      rule: _rule.text.trim(),
      validityConditions: _validity.text.trim(),
      ownership: _ownership,
      evidence: [],
    ));
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
          left: 16, right: 16, top: 16,
          bottom: MediaQuery.of(context).viewInsets.bottom + 16),
      child: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('新建洞察草稿', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 12),
          TextField(controller: _title, decoration: const InputDecoration(labelText: '标题')),
          TextField(controller: _situation, decoration: const InputDecoration(labelText: '情境')),
          TextField(controller: _stuck, decoration: const InputDecoration(labelText: '卡点')),
          TextField(controller: _turning, decoration: const InputDecoration(labelText: '转折')),
          TextField(controller: _rule, decoration: const InputDecoration(labelText: '规则')),
          TextField(controller: _validity, decoration: const InputDecoration(labelText: '适用条件')),
          DropdownButtonFormField<String>(
            initialValue: _ownership,
            decoration: const InputDecoration(labelText: '归属'),
            items: const [
              DropdownMenuItem(value: 'self_reported', child: Text('自发')),
              DropdownMenuItem(value: 'guided', child: Text('引导')),
              DropdownMenuItem(value: 'ai_draft', child: Text('AI草稿')),
            ],
            onChanged: (v) => setState(() => _ownership = v ?? 'self_reported'),
          ),
          const SizedBox(height: 12),
          FilledButton(onPressed: _saving ? null : _save, child: const Text('创建')),
        ]),
      ),
    );
  }
}

/// 纠正表单（InsightCorrectInput 全 optional，只填有改动项 + edit_note）
class _CorrectSheet extends StatefulWidget {
  final InsightCard card;
  const _CorrectSheet({required this.card});

  @override
  State<_CorrectSheet> createState() => _CorrectSheetState();
}

class _CorrectSheetState extends State<_CorrectSheet> {
  late final List<TextEditingController> _ctls;
  late final TextEditingController _title;
  late final TextEditingController _situation;
  late final TextEditingController _stuck;
  late final TextEditingController _turning;
  late final TextEditingController _rule;
  late final TextEditingController _validity;
  late final TextEditingController _editNote;

  @override
  void initState() {
    super.initState();
    _title = TextEditingController(text: widget.card.title);
    _situation = TextEditingController(text: widget.card.section('situation') ?? '');
    _stuck = TextEditingController(text: widget.card.section('stuck_point') ?? '');
    _turning = TextEditingController(text: widget.card.section('turning_point') ?? '');
    _rule = TextEditingController(text: widget.card.section('rule') ?? '');
    _validity = TextEditingController(text: widget.card.section('validity_conditions') ?? '');
    _editNote = TextEditingController();
    _ctls = [_title, _situation, _stuck, _turning, _rule, _validity, _editNote];
  }

  @override
  void dispose() {
    for (final c in _ctls) {
      c.dispose();
    }
    super.dispose();
  }

  void _submit(BuildContext ctx) {
    Navigator.of(ctx).pop(buildCorrectInput(
      title: _title.text.trim(),
      situation: _situation.text.trim(),
      stuckPoint: _stuck.text.trim(),
      turningPoint: _turning.text.trim(),
      rule: _rule.text.trim(),
      validityConditions: _validity.text.trim(),
      editNote: _editNote.text.trim(),
    ));
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
          left: 16, right: 16, top: 16,
          bottom: MediaQuery.of(context).viewInsets.bottom + 16),
      child: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('纠正洞察', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 12),
          TextField(controller: _title, decoration: const InputDecoration(labelText: '标题')),
          TextField(controller: _situation, decoration: const InputDecoration(labelText: '情境'), maxLines: 2),
          TextField(controller: _stuck, decoration: const InputDecoration(labelText: '卡点'), maxLines: 2),
          TextField(controller: _turning, decoration: const InputDecoration(labelText: '转折'), maxLines: 2),
          TextField(controller: _rule, decoration: const InputDecoration(labelText: '规则'), maxLines: 2),
          TextField(controller: _validity, decoration: const InputDecoration(labelText: '适用条件'), maxLines: 2),
          TextField(controller: _editNote, decoration: const InputDecoration(labelText: '修改说明')),
          const SizedBox(height: 12),
          FilledButton(onPressed: () => _submit(context), child: const Text('提交纠正')),
        ]),
      ),
    );
  }
}
