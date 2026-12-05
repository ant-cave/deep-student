// B6-notes 真机 Host 端到端：create → update → search → favorite →
/// folders pref → delete 全链路（真实 notes 命令）。
/// Usage: dart run bin/notes_e2e.dart [wsBase]

import 'dart:io';

import 'package:ds_flutter_client/client.dart';
import 'package:ds_flutter_client/features/notes/notes_model.dart';

Future<InvokeResult> safe(DsProtocolClient c, String cmd, Object? args) async {
  final res = await c.invoke(cmd, args);
  if (!res.ok) throw Exception('$cmd failed: ${res.error}');
  return res;
}

Future<void> main(List<String> args) async {
  final base = args.isNotEmpty ? args[0] : 'ws://127.0.0.1:1428/api/ws';
  final client = DsProtocolClient(
    base,
    baseBackoff: const Duration(milliseconds: 400),
    inFlightResendAfter: const Duration(seconds: 5),
  );
  await client.connect();
  await safe(client, 'plugin:app|version', null); // sanity
  stdout.writeln('[ok] host connected');

  final api = NotesApi(client);
  final stamp = DateTime.now().millisecondsSinceEpoch;
  final title = 'B6E2E笔记$stamp';
  var pass = 0, fail = 0;

  void check(String name, bool cond, [Object? detail]) {
    if (cond) { pass++; stdout.writeln('[pass] $name'); }
    else { fail++; stdout.writeln('[FAIL] $name ${detail ?? ''}'); }
  }

  // 1. create
  final created = await api.create(
      title: title, contentMd: '# 极限\n\n参考 [[导数]] 与 e2e 标记词 b6needle$stamp', tags: ['b6e2e']);
  check('notes_create 返回 NoteItem', created.id.isNotEmpty && created.title == title);
  stdout.writeln('  created id=${created.id}');

  // 2. get
  final got = await api.get(created.id);
  check('notes_get 回读一致', got.contentMd.contains('b6needle$stamp'));

  // 3. update
  final updated = await api.update(created.id,
      title: title, contentMd: '# 极限\n\n更新后内容 b6needle2$stamp', tags: ['b6e2e']);
  check('notes_update 生效', updated.contentMd.contains('b6needle2$stamp'));

  // 4. search（FTS 全文）
  await Future<void>.delayed(const Duration(milliseconds: 800)); // 等 reindex
  final hits = await api.search('b6needle2$stamp', limit: 10);
  check('notes_search 全文命中', hits.any((h) => h.id == created.id),
      'hits=${hits.map((h) => h.id)}');

  // 5. list_meta 包含新笔记
  final list = await api.listMeta();
  check('notes_list_meta 包含新笔记', list.any((n) => n.id == created.id));
  final inList = list.firstWhere((n) => n.id == created.id, orElse: () => created);
  check('list 字段口径 (tags/is_favorite)',
      inList.tags.contains('b6e2e') && inList.isFavorite == false);

  // 6. favorite
  await api.setFavorite(created.id, true);
  final afterFav = await api.get(created.id);
  check('notes_set_favorite 生效', afterFav.isFavorite);

  // 7. tags 聚合
  final tags = await api.listTags();
  check('notes_list_tags 包含 b6e2e', tags.contains('b6e2e'), 'tags=$tags');

  // 8. folders pref round-trip（真机持久化）
  final f = NotesFolders(folders: {
    'fld_b6$stamp': const FolderNode(title: 'B6测试目录', children: []),
  }, rootChildren: ['fld_b6$stamp']);
  await api.saveFolders(f);
  final fBack = await api.loadFolders();
  check('notes_folders pref 持久化', fBack.folders['fld_b6$stamp']?.title == 'B6测试目录');

  // 9. wikilink 解析（本地逻辑）
  check('extractWikilinks 解析', extractWikilinks(created.contentMd).contains('导数'));

  // 10. delete
  final del = await api.delete(created.id);
  check('notes_delete 返回 true', del == true);
  final listAfter = await api.listMeta();
  check('删除后 list 不再包含', !listAfter.any((n) => n.id == created.id));

  // 清理目录 pref（还原）
  await api.saveFolders(NotesFolders.fromJson(await (api.getPref('notes_folders')) ?? '')
      .removeIds({'fld_b6$stamp'}));

  stdout.writeln('\n==== B6-notes e2e: pass=$pass fail=$fail ====');
  exit(fail == 0 ? 0 : 1);
}
