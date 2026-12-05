/// B6-notes: 笔记模块数据层（协议客户端封装 + 目录树模型）。
///
/// 协议契约：/root/deep-student/contracts/ipc/L10-notes.json（精读记录见 NOTES_SPEC.md）。
/// NoteItem = {id,title,content_md,tags[],created_at,updated_at,is_favorite}
library;

import 'dart:convert';

import 'package:ds_flutter_client/client.dart';

/// 笔记条目（L10-notes.json $defs.NoteItem）。
class NoteItem {
  final String id;
  final String title;
  final String contentMd;
  final List<String> tags;
  final String createdAt;
  final String updatedAt;
  final bool isFavorite;

  const NoteItem({
    required this.id,
    required this.title,
    required this.contentMd,
    required this.tags,
    required this.createdAt,
    required this.updatedAt,
    required this.isFavorite,
  });

  factory NoteItem.fromJson(Map<String, dynamic> j) => NoteItem(
        id: j['id'] as String,
        title: (j['title'] ?? '') as String,
        contentMd: (j['content_md'] ?? '') as String,
        tags: ((j['tags'] as List?) ?? const [])
            .map((e) => e.toString())
            .toList(),
        createdAt: (j['created_at'] ?? '') as String,
        updatedAt: (j['updated_at'] ?? '') as String,
        isFavorite: j['is_favorite'] == true,
      );

  NoteItem copyWith({
    String? title,
    String? contentMd,
    List<String>? tags,
    bool? isFavorite,
    String? updatedAt,
  }) =>
      NoteItem(
        id: id,
        title: title ?? this.title,
        contentMd: contentMd ?? this.contentMd,
        tags: tags ?? this.tags,
        createdAt: createdAt,
        updatedAt: updatedAt ?? this.updatedAt,
        isFavorite: isFavorite ?? this.isFavorite,
      );
}

/// 全文搜索命中（$defs.NotesSearchHit）。
class NotesSearchHit {
  final String id;
  final String title;
  final String? snippet;
  const NotesSearchHit({required this.id, required this.title, this.snippet});

  factory NotesSearchHit.fromJson(Map<String, dynamic> j) => NotesSearchHit(
        id: j['id'] as String,
        title: (j['title'] ?? '') as String,
        snippet: j['snippet'] as String?,
      );
}

/// 目录树结构，与上游 useFolderStorage.ts 的 pref `notes_folders` 同构：
/// `{folders: {fld_xxx: {title, children[]}}, rootChildren: [id...]}`。
/// 文件夹 id 固定 `fld_` 前缀；笔记 id 出现在 children/rootChildren 中。
class NotesFolders {
  final Map<String, FolderNode> folders;
  final List<String> rootChildren;
  const NotesFolders({required this.folders, required this.rootChildren});

  factory NotesFolders.empty() =>
      const NotesFolders(folders: {}, rootChildren: []);

  factory NotesFolders.fromJson(String raw) {
    if (raw.trim().isEmpty) return NotesFolders.empty();
    try {
      final v = jsonDecode(raw);
      if (v is! Map) return NotesFolders.empty();
      final f = (v['folders'] as Map?) ?? const {};
      final rc = (v['rootChildren'] as List?) ?? const [];
      return NotesFolders(
        folders: f.map((k, value) => MapEntry(
              k.toString(),
              FolderNode(
                title: ((value as Map)['title'] ?? '') as String,
                children: (((value)['children'] as List?) ?? const [])
                    .map((e) => e.toString())
                    .toList(),
              ),
            )),
        rootChildren: rc.map((e) => e.toString()).toList(),
      );
    } catch (_) {
      return NotesFolders.empty();
    }
  }

  String toJson() => jsonEncode({
        'folders': folders.map((k, v) => MapEntry(k, {
              'title': v.title,
              'children': v.children,
            })),
        'rootChildren': rootChildren,
      });

  NotesFolders copyWith({
    Map<String, FolderNode>? folders,
    List<String>? rootChildren,
  }) =>
      NotesFolders(
        folders: folders ?? this.folders,
        rootChildren: rootChildren ?? this.rootChildren,
      );

  /// 从所有位置移除 id（含子文件夹递归清理其子树）。
  NotesFolders removeIds(Set<String> ids) {
    final newFolders = <String, FolderNode>{};
    folders.forEach((k, v) {
      if (!ids.contains(k)) {
        newFolders[k] = v.copyWith(
            children: v.children.where((c) => !ids.contains(c)).toList());
      }
    });
    return NotesFolders(
      folders: newFolders,
      rootChildren: rootChildren.where((c) => !ids.contains(c)).toList(),
    );
  }

  /// 把 id 移动到 parentId（null = 根）。
  NotesFolders moveTo(String id, String? parentId) {
    var next = removeIds({id});
    final folders = Map<String, FolderNode>.from(next.folders);
    if (parentId != null && folders.containsKey(parentId)) {
      folders[parentId] = folders[parentId]!
          .copyWith(children: [...folders[parentId]!.children, id]);
    } else {
      parentId = null;
    }
    final root = parentId == null ? [...next.rootChildren, id] : next.rootChildren;
    return NotesFolders(folders: folders, rootChildren: root);
  }
}

class FolderNode {
  final String title;
  final List<String> children;
  const FolderNode({required this.title, required this.children});

  FolderNode copyWith({String? title, List<String>? children}) =>
      FolderNode(title: title ?? this.title, children: children ?? this.children);
}

/// 内容统计，口径对齐上游 notesUtils.ts computeNoteStats：
/// wordCount = CJK 按字 + 拉丁按词；readingMinutes = wordCount/300 向上取整。
class NoteContentStats {
  final int charCount;
  final int wordCount;
  final int readingMinutes;
  const NoteContentStats(this.charCount, this.wordCount, this.readingMinutes);

  static final _cjk = RegExp(r'[\u2E80-\u2EFF\u3040-\u30FF\u31F0-\u31FF\u3400-\u4DBF\u4E00-\u9FFF\uF900-\uFAFF]');
  static final _latin = RegExp(r"[A-Za-z0-9]+(?:['’\u2019-][A-Za-z0-9]+)*");

  factory NoteContentStats.compute(String markdown) {
    if (markdown.isEmpty) return const NoteContentStats(0, 0, 0);
    final charCount = markdown.replaceAll(RegExp(r'\s'), '').length;
    final cjk = _cjk.allMatches(markdown).length;
    final latin = _latin.allMatches(markdown).length;
    final word = cjk + latin;
    final minutes = word <= 0 ? 0 : (word / 300).ceil();
    return NoteContentStats(charCount, word, minutes);
  }
}

/// wikilink 解析：抽取 [[标题]]（与上游 wikilinks.ts 的 `[[...]]` 语法对齐）。
List<String> extractWikilinks(String markdown) {
  final re = RegExp(r'\[\[([^\[\]]+)\]\]');
  return re
      .allMatches(markdown)
      .map((m) => m.group(1)!.split('|').first.trim())
      .where((t) => t.isNotEmpty)
      .toList();
}

/// 笔记 API（薄封装 DsProtocolClient，全部真机命令）。
class NotesApi {
  final DsProtocolClient client;
  NotesApi(this.client);

  Future<List<NoteItem>> listMeta({int? limit, int? offset}) async {
    final res = await client.invoke('notes_list_meta', {
      'subject': null,
      if (limit != null) 'limit': limit,
      if (offset != null) 'offset': offset,
    });
    return _decodeList(res, NoteItem.fromJson);
  }

  Future<NoteItem> get(String id) async {
    final res = await client.invoke('notes_get', {'subject': null, 'id': id});
    _check(res, 'notes_get');
    return NoteItem.fromJson((res.decoded as Map).cast<String, dynamic>());
  }

  Future<NoteItem> create(
      {required String title, required String contentMd, List<String>? tags}) async {
    final res = await client.invoke('notes_create', {
      'subject': null,
      'note': {'title': title, 'content_md': contentMd, 'tags': tags},
    });
    _check(res, 'notes_create');
    return NoteItem.fromJson((res.decoded as Map).cast<String, dynamic>());
  }

  Future<NoteItem> update(String id,
      {String? title, String? contentMd, List<String>? tags}) async {
    final res = await client.invoke('notes_update', {
      'subject': null,
      'note': {
        'id': id,
        if (title != null) 'title': title,
        if (contentMd != null) 'content_md': contentMd,
        if (tags != null) 'tags': tags,
      },
    });
    _check(res, 'notes_update');
    return NoteItem.fromJson((res.decoded as Map).cast<String, dynamic>());
  }

  Future<bool> delete(String id) async {
    final res = await client.invoke('notes_delete', {'subject': null, 'id': id});
    _check(res, 'notes_delete');
    return res.decoded == true;
  }

  Future<List<NotesSearchHit>> search(String keyword, {int? limit}) async {
    final res = await client.invoke('notes_search', {
      'subject': null,
      'keyword': keyword,
      if (limit != null) 'limit': limit,
    });
    return _decodeList(res, NotesSearchHit.fromJson);
  }

  Future<List<String>> listTags() async {
    final res = await client.invoke('notes_list_tags', {'subject': null});
    return _decodeList(res, (j) => j.toString());
  }

  Future<bool> setFavorite(String id, bool favorite) async {
    final res = await client.invoke('notes_set_favorite',
        {'subject': null, 'id': id, 'favorite': favorite});
    _check(res, 'notes_set_favorite');
    return res.ok;
  }

  Future<String?> getPref(String key) async {
    final res = await client.invoke('notes_get_pref', {'key': key});
    _check(res, 'notes_get_pref');
    return res.decoded as String?;
  }

  Future<void> setPref(String key, String value) async {
    final res =
        await client.invoke('notes_set_pref', {'key': key, 'value': value});
    _check(res, 'notes_set_pref');
  }

  Future<NotesFolders> loadFolders() async =>
      NotesFolders.fromJson(await getPref('notes_folders') ?? '');

  Future<void> saveFolders(NotesFolders f) => setPref('notes_folders', f.toJson());

  /// 笔记全文发到新对话（联动入口；协议见 PROTOCOL_NOTES.md §8）。
  Future<String?> sendNoteToNewChat(NoteItem note, {String? prompt}) async {
    final text = prompt == null || prompt.isEmpty
        ? '请帮我梳理这篇笔记的要点：\n\n# ${note.title}\n\n${note.contentMd}'
        : '$prompt\n\n# ${note.title}\n\n${note.contentMd}';
    final res = await client
        .invoke('chat_v2_create_session', {'mode': 'chat', 'title': null});
    _check(res, 'chat_v2_create_session');
    final sessionId = (res.decoded as Map)['id'] as String;
    final res2 = await client.invoke('chat_v2_send_message', {
      'request': {
        'sessionId': sessionId,
        'content': text,
        'userMessageId': 'u_${DateTime.now().microsecondsSinceEpoch}',
        'assistantMessageId': 'a_${DateTime.now().microsecondsSinceEpoch}',
      }
    });
    _check(res2, 'chat_v2_send_message');
    return sessionId;
  }
}

List<T> _decodeList<T>(InvokeResult res, T Function(Map<String, dynamic>) f) {
  _check(res, 'notes');
  final v = res.decoded;
  if (v is! List) return <T>[];
  return v
      .whereType<Map>()
      .map((m) => f(m.cast<String, dynamic>()))
      .toList();
}

void _check(InvokeResult res, String cmd) {
  if (!res.ok) throw Exception('$cmd failed: ${res.error}');
}
