import 'package:flutter/material.dart';

import '../protocol.dart';
import 'todo_page_model.dart';

/// B5-todo: 待办页 —— 结构对齐上游 TodoPage（features/todo/components）。
///
/// 上游移动形态（UI_SPEC §todo）：
/// - 顶部工具条：标题「待办」+ 未完成计数徽标
/// - 行结构（TodoItemRow）：复选框 + 标题（完成划线置灰）+ 截止日期 + 右侧
///   DotsThree 更多菜单（删除等）
/// - 底部扁平 QuickAdd 输入条（TodoQuickAdd）：Plus 图标 + 内嵌输入框 +
///   发送，**无 FAB**；新增即回列表顶部
class TodoPage extends StatefulWidget {
  final DsProtocolClient? client;
  const TodoPage({super.key, this.client});

  @override
  State<TodoPage> createState() => _TodoPageState();
}

class _TodoPageState extends State<TodoPage> {
  bool _loading = false;
  String? _error;
  String? _listId;
  List<TodoItem> _items = const [];
  final _quickAddController = TextEditingController();
  bool _adding = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _quickAddController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final client = widget.client;
    if (client == null) {
      setState(() => _error = '未连接 Host');
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    // 1) ensure inbox（幂等：已存在则原样返回）
    final inbox = await client.invoke('todo_ensure_inbox', {});
    if (!mounted) return;
    final listId = inbox.ok ? decodeTodoListId(inbox.decoded) : null;
    if (listId == null) {
      setState(() {
        _error = inbox.error ?? '收件箱获取失败';
        _loading = false;
      });
      return;
    }
    _listId = listId;
    // 2) 拉条目（含已完成，客户端分组排序）
    final res = await client.invoke('todo_list_items',
        {'listId': listId, 'includeCompleted': true, 'limit': 200});
    if (!mounted) return;
    if (res.ok) {
      final items = decodeTodoItems(res.decoded);
      sortTodos(items);
      setState(() {
        _items = items;
        _loading = false;
      });
    } else {
      setState(() {
        _error = res.error ?? '待办加载失败';
        _loading = false;
      });
    }
  }

  Future<void> _quickAdd() async {
    final client = widget.client;
    final listId = _listId;
    final title = _quickAddController.text.trim();
    if (client == null || listId == null || title.isEmpty || _adding) return;
    setState(() => _adding = true);
    final res = await client.invoke('todo_create_item',
        {'input': {'todoListId': listId, 'title': title, 'priority': 'medium'}});
    if (!mounted) return;
    setState(() => _adding = false);
    if (res.ok) {
      _quickAddController.clear();
      await _load();
    } else {
      _showError(res.error ?? '新增失败');
    }
  }

  Future<void> _toggle(TodoItem item) async {
    final client = widget.client;
    if (client == null) return;
    final res = await client.invoke(
        'todo_toggle_item', {'itemId': item.id, 'expectedUpdatedAt': item.updatedAt});
    if (!mounted) return;
    if (res.ok) {
      await _load();
    } else {
      _showError(res.error ?? '状态更新失败');
    }
  }

  Future<void> _delete(TodoItem item) async {
    final client = widget.client;
    if (client == null) return;
    final res = await client.invoke('todo_delete_item', {'itemId': item.id});
    if (!mounted) return;
    if (res.ok) {
      await _load();
    } else {
      _showError(res.error ?? '删除失败');
    }
  }

  void _showError(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), behavior: SnackBarBehavior.floating),
    );
  }

  void _confirmDelete(TodoItem t) {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('删除待办'),
        content: Text('确定删除「${t.title}」？'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('取消')),
          FilledButton(
            onPressed: () {
              Navigator.pop(context);
              _delete(t);
            },
            child: const Text('删除'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final pending = _items.where((t) => !t.isCompleted).toList();
    final done = _items.where((t) => t.isCompleted).toList();
    return Column(
      children: [
        // 工具条：标题 + 计数（上游 TodoPage header）
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
          child: Row(
            children: [
              const Text('待办',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
              const SizedBox(width: 8),
              if (pending.isNotEmpty)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: scheme.primaryContainer,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text('${pending.length}',
                      style: TextStyle(
                          fontSize: 11,
                          color: scheme.onPrimaryContainer,
                          fontWeight: FontWeight.w600)),
                ),
              const Spacer(),
              IconButton(onPressed: _load, icon: const Icon(Icons.refresh, size: 20)),
            ],
          ),
        ),
        Expanded(
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : _error != null
                  ? Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(_error!, style: TextStyle(color: scheme.error)),
                          TextButton(onPressed: _load, child: const Text('重试')),
                        ],
                      ),
                    )
                  : _items.isEmpty
                      ? Center(child: Text('暂无待办，在下方输入添加',
                          style: TextStyle(color: scheme.onSurfaceVariant)))
                      : ListView(
                          children: [
                            if (pending.isNotEmpty)
                              _sectionHeader(context, '待完成', pending.length),
                            for (final t in pending) _todoRow(context, t),
                            if (done.isNotEmpty)
                              _sectionHeader(context, '已完成', done.length),
                            for (final t in done) _todoRow(context, t),
                            const SizedBox(height: 8),
                          ],
                        ),
        ),
        // 底部扁平 QuickAdd（上游 TodoQuickAdd：Plus 图标 + 输入框，无 FAB）
        SafeArea(
          top: false,
          child: Container(
            decoration: BoxDecoration(
              border: Border(top: BorderSide(color: scheme.outlineVariant.withValues(alpha: 0.5))),
            ),
            padding: const EdgeInsets.fromLTRB(8, 6, 8, 6),
            child: Row(
              children: [
                IconButton(
                  onPressed: _adding ? null : _quickAdd,
                  icon: _adding
                      ? const SizedBox(width: 18, height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2))
                      : Icon(Icons.add, color: scheme.onSurfaceVariant),
                ),
                Expanded(
                  child: TextField(
                    controller: _quickAddController,
                    decoration: const InputDecoration(
                      hintText: '快速添加待办…',
                      isDense: true,
                      border: InputBorder.none,
                    ),
                    textInputAction: TextInputAction.done,
                    onSubmitted: (_) => _quickAdd(),
                  ),
                ),
                IconButton(
                  onPressed: _adding ? null : _quickAdd,
                  icon: Icon(Icons.send, size: 20, color: scheme.primary),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _sectionHeader(BuildContext context, String label, int n) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: Text('$label（$n）',
          style: TextStyle(
              fontSize: 12, fontWeight: FontWeight.w600, color: scheme.onSurfaceVariant)),
    );
  }

  /// 行结构对齐上游 TodoItemRow：复选框 + 标题/截止 + DotsThree 菜单。
  Widget _todoRow(BuildContext context, TodoItem t) {
    final scheme = Theme.of(context).colorScheme;
    return ListTile(
      leading: Checkbox(
        value: t.isCompleted,
        onChanged: (_) => _toggle(t),
      ),
      title: Text(
        t.title,
        style: TextStyle(
          decoration: t.isCompleted ? TextDecoration.lineThrough : null,
          color: t.isCompleted ? scheme.onSurfaceVariant : scheme.onSurface,
        ),
      ),
      subtitle: t.dueDate != null
          ? Text('截止 ${t.dueDate}',
              style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant))
          : null,
      trailing: PopupMenuButton<String>(
        icon: Icon(Icons.more_vert, size: 20, color: scheme.onSurfaceVariant),
        itemBuilder: (context) => [
          const PopupMenuItem(value: 'delete', child: Text('删除')),
        ],
        onSelected: (v) {
          if (v == 'delete') _confirmDelete(t);
        },
      ),
      onTap: () => _toggle(t),
    );
  }
}
