import 'package:flutter_test/flutter_test.dart';
import 'package:ds_flutter_client/app/todo_page_model.dart';

TodoItem mk({
  String id = 't1',
  String title = 'task',
  String status = 'pending',
  String priority = 'medium',
  String completedAt = '',
  String updatedAt = '2026-01-01T00:00:00Z',
}) =>
    TodoItem(
      id: id,
      todoListId: 'L',
      title: title,
      status: status,
      priority: priority,
      completedAt: completedAt.isEmpty ? null : completedAt,
      updatedAt: updatedAt,
    );

void main() {
  group('TodoItem.fromJson', () {
    test('camelCase', () {
      final t = TodoItem.fromJson({
        'id': 'i1',
        'todoListId': 'L1',
        'title': 'A',
        'status': 'pending',
        'priority': 'high',
        'dueDate': '2026-12-31',
        'updatedAt': 'u1',
      });
      expect(t.todoListId, 'L1');
      expect(t.dueDate, '2026-12-31');
      expect(t.isCompleted, isFalse);
    });

    test('snake_case + completed states', () {
      final t = TodoItem.fromJson({
        'id': 'i2',
        'todo_list_id': 'L2',
        'title': 'B',
        'status': 'done',
        'completed_at': '2026-12-05T01:00:00Z',
      });
      expect(t.todoListId, 'L2');
      expect(t.isCompleted, isTrue);
      final t2 = mk(status: 'completed');
      expect(t2.isCompleted, isTrue);
      final t3 = mk(completedAt: '2026-12-05T01:00:00Z');
      expect(t3.isCompleted, isTrue);
    });
  });

  group('decode helpers', () {
    test('decodeTodoListId', () {
      expect(decodeTodoListId({'id': 'abc'}), 'abc');
      expect(decodeTodoListId({'id': ''}), isNull);
      expect(decodeTodoListId(null), isNull);
      expect(decodeTodoListId('x'), isNull);
    });

    test('decodeTodoItems list and wrapper', () {
      expect(decodeTodoItems([{'id': 'a', 'title': 'x'}]), hasLength(1));
      expect(decodeTodoItems({'items': [{'id': 'b'}]}), hasLength(1));
      expect(decodeTodoItems(null), isEmpty);
      // 过滤缺 id 的脏数据
      expect(decodeTodoItems([{'title': 'no-id'}]), isEmpty);
    });

    test('decodeTodoItem', () {
      expect(decodeTodoItem({'id': 'z'})!.id, 'z');
      expect(decodeTodoItem(42), isNull);
    });
  });

  group('sortTodos', () {
    test('pending before completed; priority desc; updatedAt desc', () {
      final done = mk(id: 'done', status: 'completed', updatedAt: '9');
      final low = mk(id: 'low', priority: 'low', updatedAt: '5');
      final urgentOld = mk(id: 'urgent-old', priority: 'urgent', updatedAt: '1');
      final highNew = mk(id: 'high-new', priority: 'high', updatedAt: '8');
      final items = [done, low, urgentOld, highNew];
      sortTodos(items);
      expect(items.map((t) => t.id).toList(),
          ['urgent-old', 'high-new', 'low', 'done']);
    });
  });

  group('priorityRank', () {
    test('ordering', () {
      expect(priorityRank('urgent'), greaterThan(priorityRank('high')));
      expect(priorityRank('high'), greaterThan(priorityRank('medium')));
      expect(priorityRank('medium'), greaterThan(priorityRank('low')));
      expect(priorityRank('bogus'), 0);
    });
  });
}
