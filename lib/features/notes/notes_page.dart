/// B6-notes: 笔记模块 UI —— 列表/目录树页 + 编辑器页。
///
/// 交互结构对齐上游：
/// - 目录树：useFolderStorage.ts pref `notes_folders`（folders + rootChildren），
///   排序沿用 sortTreeChildren（文件夹永远在笔记前，modified_desc）。
/// - 编辑器：useNoteSaveEngine.ts 1500ms 防抖自动保存；预览复用 markdown_lite。
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';

import 'package:ds_flutter_client/protocol.dart';
import 'package:ds_flutter_client/app/markdown_lite.dart' as md;

import 'notes_model.dart';

const notesFoldersPrefKey = 'notes_folders';
const notesAutoSaveDebounceMs = 1500; // 上游 useNoteSaveEngine.AUTO_SAVE_DEBOUNCE_MS

// ---------------------------------------------------------------------------
// 列表页
// ---------------------------------------------------------------------------

class NotesPage extends StatefulWidget {
  final DsProtocolClient? client;
  const NotesPage({super.key, this.client});

  @override
  State<NotesPage> createState() => _NotesPageState();
}

class _NotesPageState extends State<NotesPage> {
  NotesApi? api;
  List<NoteItem> notes = [];
  NotesFolders folders = NotesFolders.empty();
  List<String> allTags = [];
  bool loading = true;
  String? error;
  String searchKeyword = '';
  List<NotesSearchHit>? searchHits;
  String? openNoteId; // 非空 = 编辑器页
  Set<String> expandedFolders = {};

  @override
  void initState() {
    super.initState();
    _reload();
  }

  NotesApi get _api {
    api ??= NotesApi(widget.client!);
    return api!;
  }

  Future<void> _reload() async {
    setState(() { loading = true; error = null; });
    try {
      final list = await _api.listMeta();
      final f = await _api.loadFolders();
      List<String> tags = const [];
      try { tags = await _api.listTags(); } catch (_) {}
      if (!mounted) return;
      setState(() {
        notes = list;
        folders = f;
        allTags = tags;
        loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() { error = '$e'; loading = false; });
    }
  }

  NoteItem? _noteById(String id) {
    for (final n in notes) { if (n.id == id) return n; }
    return null;
  }

  /// sortTreeChildren 语义：文件夹优先；笔记按 updated_at 倒序。
  List<Widget> _buildTreeRows(List<String> children, int depth) {
    final rows = <Widget>[];
    final folderIds = children.where((c) => folders.folders.containsKey(c)).toList()
      ..sort((a, b) => folders.folders[a]!.title.toLowerCase()
          .compareTo(folders.folders[b]!.title.toLowerCase()));
    final noteIds = children.where((c) => !folders.folders.containsKey(c)).toList()
      ..sort((a, b) {
        final na = _noteById(a), nb = _noteById(b);
        return (nb?.updatedAt ?? '').compareTo(na?.updatedAt ?? '');
      });
    for (final fid in folderIds) {
      final folder = folders.folders[fid]!;
      final expanded = expandedFolders.contains(fid);
      rows.add(InkWell(
        onTap: () => setState(() => expanded
            ? expandedFolders.remove(fid)
            : expandedFolders.add(fid)),
        onLongPress: () => _folderMenu(fid, folder),
        child: Container(
          color: Theme.of(context).colorScheme.surfaceContainerHighest.withAlpha(60),
          padding: EdgeInsets.only(left: 16.0 + depth * 16, top: 10, bottom: 10, right: 12),
          child: Row(children: [
            Icon(expanded ? Icons.folder_open : Icons.folder, size: 20,
                color: Theme.of(context).colorScheme.primary),
            const SizedBox(width: 8),
            Expanded(child: Text(folder.title, maxLines: 1, overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w600))),
            Text('${folder.children.length}',
                style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.outline)),
          ]),
        ),
      ));
      if (expanded) rows.addAll(_buildTreeRows(folder.children, depth + 1));
    }
    for (final nid in noteIds) {
      final n = _noteById(nid);
      if (n == null) continue;
      rows.add(_noteTile(n, depth));
    }
    return rows;
  }

  Widget _noteTile(NoteItem n, int depth) {
    final theme = Theme.of(context);
    return ListTile(
      contentPadding: EdgeInsets.only(left: 16.0 + depth * 16, right: 8),
      leading: Icon(n.isFavorite ? Icons.star : Icons.description,
          size: 22, color: n.isFavorite ? Colors.amber : theme.colorScheme.outline),
      title: Text(n.title.trim().isEmpty ? '未命名' : n.title,
          maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Padding(
        padding: const EdgeInsets.only(top: 2),
        child: Text('修改于 ${_fmtTime(n.updatedAt)} · ${NoteContentStats.compute(n.contentMd).wordCount} 字',
            maxLines: 1, overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 12, color: theme.colorScheme.outline)),
      ),
      trailing: PopupMenuButton<String>(
        onSelected: (v) => _noteAction(v, n),
        itemBuilder: (_) => [
          PopupMenuItem(value: 'fav', child: Text(n.isFavorite ? '取消收藏' : '收藏')),
          const PopupMenuItem(value: 'rename', child: Text('重命名')),
          const PopupMenuItem(value: 'move', child: Text('移动到…')),
          const PopupMenuItem(value: 'delete', child: Text('删除')),
        ],
      ),
      onTap: () => setState(() => openNoteId = n.id),
      onLongPress: () => _noteMenu(n),
    );
  }

  Future<void> _noteAction(String action, NoteItem n) async {
    switch (action) {
      case 'fav':
        await _api.setFavorite(n.id, !n.isFavorite);
        await _reload();
        break;
      case 'rename':
        await _renameNote(n);
        break;
      case 'move':
        await _pickFolderAndMove(n.id);
        break;
      case 'delete':
        final ok = await showDialog<bool>(context: context, builder: (c) => AlertDialog(
          title: const Text('删除笔记'),
          content: Text('确定删除「${n.title.isEmpty ? '未命名' : n.title}」？（直接删除，不进回收站）'),
          actions: [TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('取消')),
            FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('删除'))],
        ));
        if (ok == true) {
          await _api.delete(n.id);
          await _reload();
        }
        break;
    }
  }

  void _noteMenu(NoteItem n) => _noteAction('fav', n);

  Future<void> _renameNote(NoteItem n) async {
    final ctrl = TextEditingController(text: n.title);
    final ok = await showDialog<bool>(context: context, builder: (c) => AlertDialog(
      title: const Text('重命名笔记'),
      content: TextField(controller: ctrl, autofocus: true,
          decoration: const InputDecoration(hintText: '标题')),
      actions: [TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('取消')),
        FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('确定'))],
    ));
    if (ok == true && ctrl.text.trim().isNotEmpty) {
      await _api.update(n.id, title: ctrl.text.trim());
      await _reload();
    }
  }

  Future<void> _folderMenu(String fid, FolderNode folder) async {
    final action = await showDialog<String>(context: context, builder: (c) => SimpleDialog(
      title: Text(folder.title),
      children: [
        SimpleDialogOption(onPressed: () => Navigator.pop(c, 'newNote'), child: const Text('在此文件夹新建笔记')),
        SimpleDialogOption(onPressed: () => Navigator.pop(c, 'newFolder'), child: const Text('新建子文件夹')),
        SimpleDialogOption(onPressed: () => Navigator.pop(c, 'rename'), child: const Text('重命名')),
        SimpleDialogOption(onPressed: () => Navigator.pop(c, 'delete'), child: const Text('删除文件夹')),
      ],
    ));
    if (action == null) return;
    switch (action) {
      case 'newNote':
        await _createNote(parentId: fid);
        break;
      case 'newFolder':
        await _createFolder(parentId: fid);
        break;
      case 'rename':
        await _renameFolder(fid, folder);
        break;
      case 'delete':
        // 上游 collectFolderSubtreeIds：连同子树整体移除结构（笔记本体保留为游离态）。
        final ids = <String>{fid};
        void collect(String id) {
          final f = folders.folders[id];
          if (f == null) return;
          for (final c in f.children) { if (folders.folders.containsKey(c)) { ids.add(c); collect(c); } }
        }
        collect(fid);
        setState(() { folders = folders.removeIds(ids); });
        await _api.saveFolders(folders);
        break;
    }
  }

  Future<void> _renameFolder(String fid, FolderNode folder) async {
    final ctrl = TextEditingController(text: folder.title);
    final ok = await showDialog<bool>(context: context, builder: (c) => AlertDialog(
      title: const Text('重命名文件夹'),
      content: TextField(controller: ctrl, autofocus: true),
      actions: [TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('取消')),
        FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('确定'))],
    ));
    if (ok == true && ctrl.text.trim().isNotEmpty) {
      final f = Map<String, FolderNode>.from(folders.folders);
      f[fid] = folder.copyWith(title: ctrl.text.trim());
      setState(() { folders = folders.copyWith(folders: f); });
      await _api.saveFolders(folders);
    }
  }

  Future<void> _createFolder({String? parentId}) async {
    final fid = 'fld_${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}';
    setState(() {
      folders = folders.copyWith(
        folders: {...folders.folders, fid: const FolderNode(title: '新建文件夹', children: [])},
        rootChildren: parentId == null ? [...folders.rootChildren, fid] : folders.rootChildren,
      );
      if (parentId != null && folders.folders.containsKey(parentId)) {
        final f = Map<String, FolderNode>.from(folders.folders);
        f[parentId] = f[parentId]!.copyWith(children: [...f[parentId]!.children, fid]);
        folders = folders.copyWith(folders: f);
      }
      expandedFolders.add(parentId ?? fid);
    });
    await _api.saveFolders(folders);
  }

  Future<void> _pickFolderAndMove(String noteId) async {
    final picked = await showDialog<String>(context: context, builder: (c) => SimpleDialog(
      title: const Text('移动到…'),
      children: [
        SimpleDialogOption(onPressed: () => Navigator.pop(c, ''), child: const Text('📌 根目录')),
        for (final e in folders.folders.entries)
          SimpleDialogOption(onPressed: () => Navigator.pop(c, e.key), child: Text('📁 ${e.value.title}')),
      ],
    ));
    if (picked == null) return;
    setState(() { folders = folders.moveTo(noteId, picked.isEmpty ? null : picked); });
    await _api.saveFolders(folders);
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('已移动')));
  }

  Future<void> _createNote({String? parentId}) async {
    try {
      final n = await _api.create(title: '', contentMd: '');
    // 新笔记加入列表；结构里若已存在（不会）也无妨，moveTo 会先移除重复位置
    setState(() {
      notes = [n, ...notes];
      folders = folders.moveTo(n.id, parentId);
      openNoteId = n.id;
    });
    await _api.saveFolders(folders);
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('创建失败: $e')));
    }
  }

  Future<void> _runSearch(String kw) async {
    setState(() { searchKeyword = kw; });
    if (kw.trim().isEmpty) { setState(() { searchHits = null; }); return; }
    try {
      final hits = await _api.search(kw.trim(), limit: 50);
      if (!mounted) return;
      setState(() { searchHits = hits; });
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('搜索失败: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    if (openNoteId != null) {
      final n = _noteById(openNoteId!);
      if (n == null) { openNoteId = null; }
      else {
        return NoteEditorPage(
          client: widget.client,
          note: n,
          onSaved: (updated) {
            setState(() { notes = notes.map((x) => x.id == updated.id ? updated : x).toList(); });
          },
          onClose: () => setState(() { openNoteId = null; }),
        );
      }
    }
    return Scaffold(
      appBar: AppBar(
        title: const Text('笔记'),
        actions: [
          IconButton(icon: const Icon(Icons.create_new_folder_outlined),
              tooltip: '新建文件夹', onPressed: () => _createFolder()),
          IconButton(icon: const Icon(Icons.add), tooltip: '新建笔记', onPressed: () => _createNote()),
        ],
      ),
      body: Column(children: [
        Padding(padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
          child: TextField(
            decoration: const InputDecoration(
              prefixIcon: Icon(Icons.search), hintText: '全文搜索笔记…',
              isDense: true, border: OutlineInputBorder()),
            onSubmitted: _runSearch,
            onChanged: (v) { if (v.isEmpty) setState(() { searchHits = null; searchKeyword = ''; }); },
          )),
        if (allTags.isNotEmpty)
          SizedBox(height: 36, child: ListView(scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            children: [for (final t in allTags)
              Padding(padding: const EdgeInsets.only(right: 8),
                child: ActionChip(label: Text('#$t', style: const TextStyle(fontSize: 12)),
                  onPressed: () => _runSearch(t)))],
          )),
        Expanded(
          child: loading
              ? const Center(child: CircularProgressIndicator())
              : error != null
                  ? Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
                      Text('加载失败: $error', textAlign: TextAlign.center),
                      TextButton(onPressed: _reload, child: const Text('重试'))]))
                  : _searchHits != null
                      ? _buildSearchResults()
                      : RefreshIndicator(onRefresh: _reload,
                          child: ListView(children: [
                            if (notes.isEmpty && folders.rootChildren.isEmpty)
                              const Padding(padding: EdgeInsets.all(32),
                                child: Center(child: Text('还没有笔记，点右上角 ＋ 新建')),
                              ),
                            ..._buildTreeRows(folders.rootChildren, 0),
                            // 游离笔记（不在任何文件夹里）
                            ...notes.where((n) => !_inStructure(n.id))
                                .map((n) => _noteTile(n, 0)),
                          ])),
        ),
      ]),
    );
  }

  List<NotesSearchHit>? get _searchHits => searchKeyword.isEmpty ? null : searchHits;

  Widget _buildSearchResults() {
    final hits = _searchHits!;
    if (hits.isEmpty) return const Center(child: Text('无结果'));
    return ListView(children: [
      for (final h in hits)
        ListTile(
          leading: const Icon(Icons.search),
          title: Text(h.title.isEmpty ? '未命名' : h.title),
          subtitle: h.snippet == null ? null : Text(h.snippet!, maxLines: 2, overflow: TextOverflow.ellipsis),
          onTap: () async {
            try {
              final n = await _api.get(h.id);
              if (!mounted) return;
              setState(() { if (!notes.any((x) => x.id == n.id)) notes = [n, ...notes]; openNoteId = n.id; });
            } catch (_) {}
          },
        )
    ]);
  }

  bool _inStructure(String noteId) {
    if (folders.rootChildren.contains(noteId)) return true;
    for (final f in folders.folders.values) { if (f.children.contains(noteId)) return true; }
    return false;
  }

  String _fmtTime(String iso) {
    final t = DateTime.tryParse(iso);
    if (t == null) return iso;
    final now = DateTime.now();
    if (t.year == now.year && t.month == now.month && t.day == now.day) {
      return '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
    }
    return '${t.month}/${t.day}';
  }
}

// ---------------------------------------------------------------------------
// 编辑器页
// ---------------------------------------------------------------------------

class NoteEditorPage extends StatefulWidget {
  final DsProtocolClient? client;
  final NoteItem note;
  final void Function(NoteItem updated)? onSaved;
  final VoidCallback? onClose;
  const NoteEditorPage({super.key, required this.note, this.client, this.onSaved, this.onClose});

  @override
  State<NoteEditorPage> createState() => _NoteEditorPageState();
}

class _NoteEditorPageState extends State<NoteEditorPage> {
  late TextEditingController titleCtrl;
  late TextEditingController bodyCtrl;
  NotesApi? api;
  Timer? _debounce;
  bool saving = false;
  bool saved = true;
  bool previewMode = false;
  NoteItem? current;
  String? sendingToChat;

  @override
  void initState() {
    super.initState();
    titleCtrl = TextEditingController(text: widget.note.title);
    bodyCtrl = TextEditingController(text: widget.note.contentMd);
    titleCtrl.addListener(_scheduleSave);
    bodyCtrl.addListener(_scheduleSave);
    current = widget.note;
  }

  NotesApi get _api {
    api ??= NotesApi(widget.client!);
    return api!;
  }

  void _scheduleSave() {
    saved = false;
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: notesAutoSaveDebounceMs), _saveNow);
    if (mounted) setState(() {});
  }

  Future<void> _saveNow() async {
    if (saving || current == null) return;
    saving = true;
    if (mounted) setState(() {});
    try {
      final updated = await _api.update(current!.id,
          title: titleCtrl.text, contentMd: bodyCtrl.text, tags: current!.tags);
      current = updated;
      saved = true;
      widget.onSaved?.call(updated);
    } catch (_) {
      saved = false;
    }
    saving = false;
    if (mounted) setState(() {});
  }

  Future<void> _sendToNewChat() async {
    setState(() { sendingToChat = '创建会话中…'; });
    try {
      final note = (current ?? widget.note)
          .copyWith(title: titleCtrl.text, contentMd: bodyCtrl.text);
      final sessionId = await _api.sendNoteToNewChat(note);
      if (!mounted) return;
      setState(() { sendingToChat = null; });
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(sessionId != null ? '已发送到新会话 $sessionId' : '发送失败')));
    } catch (e) {
      if (!mounted) return;
      setState(() { sendingToChat = null; });
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('发送失败: $e')));
    }
  }

  /// 预览里的 [[wikilink]] 点击：已存在则跳转，否则提示创建（上游 createFromWikilink 语义）。
  void _handleWikilinkTap(String title) async {
    try {
      final hits = await _api.search(title, limit: 5);
      NoteItem? target;
      for (final h in hits) {
        if (h.title.trim() == title.trim()) {
          target = await _api.get(h.id);
          break;
        }
      }
      if (!mounted) return;
      if (target != null) {
        widget.onSaved?.call(target);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('打开「${target.title}」')));
      } else {
        final ok = await showDialog<bool>(context: context, builder: (c) => AlertDialog(
          title: Text('创建「$title」？'),
          content: const Text('该 wikilink 指向的笔记不存在，是否创建同名笔记？'),
          actions: [TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('取消')),
            FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('创建'))],
        ));
        if (ok == true) {
          final n = await _api.create(title: title, contentMd: '# $title\n\n');
          if (!mounted) return;
          widget.onSaved?.call(n);
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('已创建「$title」')));
        }
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    titleCtrl.dispose();
    bodyCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final stats = NoteContentStats.compute(bodyCtrl.text);
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(icon: const Icon(Icons.arrow_back),
            onPressed: () { _saveNow(); widget.onClose?.call(); }),
        title: Text(saved ? '已保存' : (saving ? '保存中…' : '编辑中…'),
            style: TextStyle(fontSize: 14, color: theme.colorScheme.outline)),
        actions: [
          IconButton(icon: Icon(previewMode ? Icons.edit : Icons.visibility),
              tooltip: previewMode ? '编辑' : '预览',
              onPressed: () { _saveNow(); setState(() { previewMode = !previewMode; }); }),
          IconButton(icon: const Icon(Icons.chat_bubble_outline), tooltip: '发到新会话',
              onPressed: sendingToChat == null ? _sendToNewChat : null),
        ],
      ),
      body: Column(children: [
        Padding(padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          child: TextField(controller: titleCtrl,
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
            decoration: const InputDecoration(hintText: '标题', border: InputBorder.none))),
        Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
          child: Row(children: [
            Text('${stats.wordCount} 字 · 约 ${stats.readingMinutes} 分钟',
                style: TextStyle(fontSize: 12, color: theme.colorScheme.outline)),
          ])),
        const Divider(height: 1),
        Expanded(
          child: previewMode
              ? _Preview(source: bodyCtrl.text, onWikilink: _handleWikilinkTap)
              : TextField(
                  controller: bodyCtrl,
                  maxLines: null,
                  expands: true,
                  textAlignVertical: TextAlignVertical.top,
                  decoration: const InputDecoration(
                    hintText: '用 Markdown 书写… [[标题]] 可链接其他笔记',
                    border: InputBorder.none,
                    contentPadding: EdgeInsets.all(16)),
                ),
        ),
      ]),
    );
  }
}

/// 预览：markdown_lite 渲染 + wikilink 点击区。
class _Preview extends StatelessWidget {
  final String source;
  final void Function(String title) onWikilink;
  const _Preview({required this.source, required this.onWikilink});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final baseStyle = Theme.of(context).textTheme.bodyLarge ?? const TextStyle(fontSize: 15);
    // 简单拆行内 wikilink：把 [[x]] 替换为可点 TapGestureRecognizer 片段。
    final widgets = <Widget>[];
    final re = RegExp(r'\[\[([^\[\]]+)\]\]');
    var start = 0;
    for (final m in re.allMatches(source)) {
      if (m.start > start) {
        widgets.addAll(md.renderMarkdown(source.substring(start, m.start), baseStyle, scheme));
      }
      final title = m.group(1)!.split('|').first.trim();
      final span = TextSpan(
        text: '🔗 $title',
        style: TextStyle(color: scheme.primary, decoration: TextDecoration.underline),
        recognizer: TapGestureRecognizer()..onTap = () => onWikilink(title),
      );
      widgets.add(Text.rich(span));
      start = m.end;
    }
    if (start < source.length) {
      widgets.addAll(md.renderMarkdown(source.substring(start), baseStyle, scheme));
    }
    if (widgets.isEmpty) widgets.add(Text('（空）', style: TextStyle(color: scheme.outline)));
    return ListView(padding: const EdgeInsets.all(16), children: widgets);
  }
}

