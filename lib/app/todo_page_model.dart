/// B5-todo: 待办模型（上游 features/todo 命令契约的纯函数解析）。
///
/// 后端命令（L13 契约 / crates/dstu-vfs/src/vfs/todo_handlers.rs）：
/// - todo_ensure_inbox → VfsTodoList（进入页面时保证收件箱存在）
/// - todo_list_items {listId, includeCompleted, limit, offset} → VfsTodoItem[]
/// - todo_create_item {todoListId, title, priority?...} → VfsTodoItem
/// - todo_toggle_item {itemId, expectedUpdatedAt?} → VfsTodoItem
/// - todo_update_item {input:{id, title?...}} → VfsTodoItem
/// - todo_delete_item {itemId} → null
library;

class TodoItem {
  final String id;
  final String todoListId;
  final String title;
  final String status; // 'pending' | 'completed' | ...
  final String priority;
  final String? dueDate;
  final String? completedAt;
  final String updatedAt;

  TodoItem({
    required this.id,
    required this.todoListId,
    required this.title,
    required this.status,
    required this.priority,
    this.dueDate,
    this.completedAt,
    required this.updatedAt,
  });

  bool get isCompleted =>
      status == 'completed' || status == 'done' || completedAt != null;

  static String? _s(Object? v) => v is String && v.isNotEmpty ? v : null;

  factory TodoItem.fromJson(Map json) => TodoItem(
        id: json['id'] as String? ?? '',
        todoListId: json['todoListId'] as String? ?? json['todo_list_id'] as String? ?? '',
        title: json['title'] as String? ?? '',
        status: json['status'] as String? ?? 'pending',
        priority: json['priority'] as String? ?? 'medium',
        dueDate: _s(json['dueDate'] ?? json['due_date']),
        completedAt: _s(json['completedAt'] ?? json['completed_at']),
        updatedAt: json['updatedAt'] as String? ?? json['updated_at'] as String? ?? '',
      );
}

/// 解码 VfsTodoList（取 id 用）。
String? decodeTodoListId(Object? decoded) {
  if (decoded is Map) {
    final id = decoded['id'];
    if (id is String && id.isNotEmpty) return id;
  }
  return null;
}

List<TodoItem> decodeTodoItems(Object? decoded) {
  final List raw;
  if (decoded is List) {
    raw = decoded;
  } else if (decoded is Map && decoded['items'] is List) {
    raw = decoded['items'] as List;
  } else {
    return const [];
  }
  return raw
      .whereType<Map>()
      .map(TodoItem.fromJson)
      .where((t) => t.id.isNotEmpty)
      .toList();
}

/// 解码单个 todo item（toggle/create/update 返回）。
TodoItem? decodeTodoItem(Object? decoded) =>
    decoded is Map ? TodoItem.fromJson(decoded) : null;

/// 待办排序：未完成在前，同组按优先级降序（urgent>high>medium>low/none），
/// 再按 updatedAt 新的在前（上游 stores 里 pending-first 语义的简化版）。
int priorityRank(String p) => switch (p.toLowerCase()) {
      'urgent' => 4,
      'high' => 3,
      'medium' => 2,
      'low' => 1,
      _ => 0,
    };

void sortTodos(List<TodoItem> items) {
  items.sort((a, b) {
    if (a.isCompleted != b.isCompleted) return a.isCompleted ? 1 : -1;
    final pr = priorityRank(b.priority).compareTo(priorityRank(a.priority));
    if (pr != 0) return pr;
    return b.updatedAt.compareTo(a.updatedAt);
  });
}
