// workbench_model_test.dart — 工作台模型单测
import 'package:flutter_test/flutter_test.dart';
import 'package:ds_flutter_client/features/workbench/workbench_model.dart';

void main() {
  group('解析（L04 defs）', () {
    test('WorkspaceInfo 全字段 + displayName 兜底', () {
      final w = WorkspaceInfo.fromJson({
        'id': 'ws_abcdef12', 'name': null, 'status': 'active',
        'creator_session_id': 's1', 'created_at': '2026-01-01T00:00:00Z',
        'updated_at': '2026-01-02T00:00:00Z',
      });
      expect(w.status, 'active');
      expect(w.displayName, '工作区 ws_abcde');
      final w2 = WorkspaceInfo.fromJson({
        'id': 'x', 'name': '命名', 'status': '', 'creator_session_id': '',
        'created_at': '', 'updated_at': '',
      });
      expect(w2.displayName, '命名');
    });
    test('DocumentInfo version 容错', () {
      final d = DocumentInfo.fromJson({
        'id': 'd1', 'doc_type': 'md', 'title': '文档', 'version': 'bad',
        'updated_by': 'u', 'updated_at': '2026-01-01T00:00:00Z',
      });
      expect(d.version, 0);
      expect(d.docType, 'md');
    });
    test('列表解析 null/空容错', () {
      expect(parseSessionList(null), isEmpty);
      expect(parseWorkspaceList([]), isEmpty);
      expect(parseDocumentList(null), isEmpty);
      expect(parseWorkspace('no'), isNull);
      expect(parseDocumentContent(123), isNull);
      expect(parseDocumentContent('正文'), '正文');
    });
  });

  group('WorkbenchDocSwitcher（多文档切换 LRU）', () {
    test('open 置顶 + active', () {
      final s = WorkbenchDocSwitcher();
      s.open('a');
      s.open('b');
      expect(s.openIds, ['b', 'a']);
      expect(s.activeId, 'b');
    });
    test('maxOpen 淘汰最旧', () {
      final s = WorkbenchDocSwitcher(maxOpen: 3);
      for (final id in ['a', 'b', 'c', 'd', 'e']) {
        s.open(id);
      }
      expect(s.openIds, ['e', 'd', 'c']);
      expect(s.activeId, 'e');
    });
    test('activate 重排 + close 激活回退', () {
      final s = WorkbenchDocSwitcher();
      s.open('a');
      s.open('b');
      s.open('c');
      s.activate('a');
      expect(s.openIds.first, 'a');
      s.close('a');
      expect(s.activeId, 'c');
      s.close('c');
      s.close('b');
      expect(s.activeId, isNull);
      expect(s.openIds, isEmpty);
    });
    test('close 未打开文档无副作用', () {
      final s = WorkbenchDocSwitcher();
      s.open('a');
      s.close('zzz');
      expect(s.openIds, ['a']);
      expect(s.activeId, 'a');
    });
    test('重复 open 去重置顶', () {
      final s = WorkbenchDocSwitcher();
      s.open('a');
      s.open('b');
      s.open('a');
      expect(s.openIds, ['a', 'b']);
      expect(s.activeId, 'a');
    });
  });
}
