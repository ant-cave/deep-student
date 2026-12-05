import 'package:flutter/material.dart';

import '../protocol.dart';
import 'todo_page_model.dart';

/// B5-todo: 待办页（上游 features/todo 移动形态对齐）。
///
/// - 进入时 todo_ensure_inbox 拿收件箱列表，todo_list_items 拉条目
/// - 增（todo_create_item）/ 勾选（todo_toggle_item）/ 删（todo_delete_item）
/// - 失败给出明确错误提示（写操作在只读 Host 上会报错而非静默）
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

  @override
  void initState() {
    super.initState();
    _load();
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

  Future<void> _add(String title) async {
    final client = widget.client;
    final listId = _listId;
    if (client == null || listId == null || title.trim().isEmpty) return;
    final res = await client.invoke('todo_create_item',
        {'input': {'todoListId': listId, 'title': title.trim(), 'priority': 'medium'}});
    if (!mounted) return;
    if (res.ok) {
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

  Future<void> _showAddDialog() async {
    final controller = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('新建待办'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(hintText: '要做什么？'),
          onSubmitted: (_) => Navigator.pop(context, true),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('取消')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('添加')),
        ],
      ),
    );
    if (ok == true) await _add(controller.text);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final pending = _items.where((t) => !t.isCompleted).toList();
    final done = _items.where((t) => t.isCompleted).toList();
    return Scaffold(
      floatingActionButton: FloatingActionButton(
        onPressed: _showAddDialog,
        child: const Icon(Icons.add),
      ),
      body: _loading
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
                  ? Center(child: Text('暂无待办，点 + 新建', style: TextStyle(color: scheme.onSurfaceVariant)))
                  : ListView(
                      children: [
                        if (pending.isNotEmpty)
                          _sectionHeader(context, '待完成', pending.length),
                        for (final t in pending) _todoTile(context, t),
                        if (done.isNotEmpty) _sectionHeader(context, '已完成', done.length),
                        for (final t in done) _todoTile(context, t),
                      ],
                    ),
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

  Widget _todoTile(BuildContext context, TodoItem t) {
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
          ? Text('截止 $t.dueDate'.replaceFirst(r'$t', '').replaceFirst('dueDate', t.dueDate!),
              style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant))
          : null,
      trailing: IconButton(
        icon: Icon(Icons.delete_outline, size: 20, color: scheme.onSurfaceVariant),
        onPressed: () => _delete(t),
      ),
    );
  }
}
