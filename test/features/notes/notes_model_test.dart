// B6-notes 单元测试：纯逻辑（模型解析 / 目录树 / 统计 / wikilink）。
// 协议字段以 /root/deep-student/contracts/ipc/L10-notes.json $defs 为准。
import 'package:flutter_test/flutter_test.dart';
import 'package:ds_flutter_client/features/notes/notes_model.dart';

void main() {
  group('NoteItem.fromJson', () {
    test('解析完整 NoteItem', () {
      final n = NoteItem.fromJson({
        'id': 'nt_1',
        'title': '高数笔记',
        'content_md': '# 极限',
        'tags': ['math', 'ch1'],
        'created_at': '2026-12-05T02:00:00Z',
        'updated_at': '2026-12-05T03:00:00Z',
        'is_favorite': true,
      });
      expect(n.id, 'nt_1');
      expect(n.title, '高数笔记');
      expect(n.tags, ['math', 'ch1']);
      expect(n.isFavorite, true);
    });

    test('缺省字段容错（tags 缺失 / is_favorite 非 bool）', () {
      final n = NoteItem.fromJson({
        'id': 'nt_2',
        'title': null,
        'content_md': '',
        'created_at': '',
        'updated_at': '',
      });
      expect(n.title, '');
      expect(n.tags, isEmpty);
      expect(n.isFavorite, false);
    });

    test('copyWith 保留未改字段', () {
      final n = const NoteItem(
        id: 'a', title: 't', contentMd: 'c', tags: [], createdAt: '', updatedAt: 'u1', isFavorite: false);
      final m = n.copyWith(title: 't2', updatedAt: 'u2');
      expect(m.title, 't2');
      expect(m.updatedAt, 'u2');
      expect(m.contentMd, 'c');
    });
  });

  group('NotesFolders（上游 useFolderStorage.ts pref notes_folders 同构）', () {
    test('round-trip json', () {
      final f = NotesFolders(folders: {
        'fld_a': const FolderNode(title: '数学', children: ['nt_1', 'fld_b']),
        'fld_b': const FolderNode(title: '线代', children: ['nt_2']),
      }, rootChildren: ['fld_a', 'nt_3']);
      final back = NotesFolders.fromJson(f.toJson());
      expect(back.folders['fld_a']!.title, '数学');
      expect(back.folders['fld_a']!.children, ['nt_1', 'fld_b']);
      expect(back.rootChildren, ['fld_a', 'nt_3']);
    });

    test('坏 JSON / 空串回退 empty', () {
      expect(NotesFolders.fromJson('not-json').rootChildren, isEmpty);
      expect(NotesFolders.fromJson('').folders, isEmpty);
    });

    test('removeIds 连同子文件夹清理', () {
      final f = NotesFolders(folders: {
        'fld_a': const FolderNode(title: 'A', children: ['nt_1', 'fld_b']),
        'fld_b': const FolderNode(title: 'B', children: ['nt_2']),
      }, rootChildren: ['fld_a', 'nt_3']);
      final next = f.removeIds({'fld_a', 'fld_b'});
      expect(next.folders.containsKey('fld_a'), false);
      expect(next.rootChildren, ['nt_3']);
    });

    test('moveTo 移动笔记到文件夹 / 回根', () {
      final f = NotesFolders(folders: {
        'fld_a': const FolderNode(title: 'A', children: []),
      }, rootChildren: ['nt_1']);
      final moved = f.moveTo('nt_1', 'fld_a');
      expect(moved.rootChildren.contains('nt_1'), false);
      expect(moved.folders['fld_a']!.children, ['nt_1']);
      final backRoot = moved.moveTo('nt_1', null);
      expect(backRoot.rootChildren, ['nt_1']);
      expect(backRoot.folders['fld_a']!.children, isEmpty);
    });
  });

  group('NoteContentStats（口径对齐上游 computeNoteStats）', () {
    test('空内容', () {
      final s = NoteContentStats.compute('');
      expect(s.charCount, 0);
      expect(s.wordCount, 0);
      expect(s.readingMinutes, 0);
    });

    test('中文按字 + 英文按词', () {
      final s = NoteContentStats.compute('极限 lim  \nword'); // CJK=2, latin=lim+word=2 → 4
      expect(s.wordCount, 4);
      expect(s.charCount, '极限lim\nword'.replaceAll('\n', '').length); // 9 非空白
      expect(s.readingMinutes, 1); // 4/300 → ceil=1
    });

    test('阅读时间向上取整', () {
      final s = NoteContentStats.compute('汉' * 301);
      expect(s.wordCount, 301);
      expect(s.readingMinutes, 2);
    });
  });

  group('extractWikilinks（上游 wikilinks.ts [[...]] 语法）', () {
    test('抽取与去重语义', () {
      final links = extractWikilinks('见 [[极限]] 与 [[导数|微导]] 和 [[ 极限 ]]');
      expect(links, ['极限', '导数', '极限']);
    });
    test('无链接返回空', () {
      expect(extractWikilinks('no link [x], plain text'), isEmpty);
    });
  });
}
