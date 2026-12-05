import 'package:flutter_test/flutter_test.dart';
import 'package:ds_flutter_client/app/protocol_stream.dart';
import 'package:ds_flutter_client/app/learning_hub_model.dart';

Map nodeJson({String type = 'file', String name = 'a.md', int updatedAt = 100, int? childCount, String previewType = ''}) =>
    {
      'id': 'n-$name',
      'path': '/$name',
      'name': name,
      'type': type,
      'createdAt': 50,
      'updatedAt': updatedAt,
      if (childCount != null) 'childCount': childCount,
      if (previewType.isNotEmpty) 'previewType': previewType,
    };

void main() {
  group('DstuNode.fromJson', () {
    test('parses required fields', () {
      final n = DstuNode.fromJson(nodeJson(name: '笔记.md', updatedAt: 123));
      expect(n.id, 'n-笔记.md');
      expect(n.path, '/笔记.md');
      expect(n.name, '笔记.md');
      expect(n.updatedAt, 123);
      expect(n.isFolder, isFalse);
    });

    test('infers previewType from extension when absent (filePreviewResolver 优先级 previewType > 扩展名)', () {
      expect(DstuNode.fromJson(nodeJson(name: 'x.pdf')).previewType, 'pdf');
      expect(DstuNode.fromJson(nodeJson(name: 'x.mp4')).previewType, 'video');
      expect(DstuNode.fromJson(nodeJson(name: 'x.mp3')).previewType, 'audio');
      expect(DstuNode.fromJson(nodeJson(name: 'x.png')).previewType, 'image');
      expect(DstuNode.fromJson(nodeJson(name: 'x.md')).previewType, 'markdown');
      expect(DstuNode.fromJson(nodeJson(name: 'x.txt')).previewType, 'markdown');
    });

    test('explicit previewType wins over extension', () {
      expect(DstuNode.fromJson(nodeJson(name: 'x.pdf', previewType: 'markdown')).previewType, 'markdown');
    });

    test('folder node', () {
      final n = DstuNode.fromJson(nodeJson(type: 'folder', name: 'dir', childCount: 3));
      expect(n.isFolder, isTrue);
      expect(n.childCount, 3);
    });
  });

  group('compareFinderEntries (finderStore: folders first, updatedAt desc)', () {
    test('folders before files', () {
      final f = DstuNode.fromJson(nodeJson(type: 'folder', name: 'dir', updatedAt: 1));
      final file = DstuNode.fromJson(nodeJson(name: 'z.md', updatedAt: 999));
      expect(compareFinderEntries(f, file), -1);
      expect(compareFinderEntries(file, f), 1);
    });

    test('newer first within same kind', () {
      final a = DstuNode.fromJson(nodeJson(name: 'a.md', updatedAt: 100));
      final b = DstuNode.fromJson(nodeJson(name: 'b.md', updatedAt: 200));
      expect(compareFinderEntries(a, b), 1); // b newer → a after b
      expect(compareFinderEntries(b, a), -1);
    });
  });

  group('parsePagination (chat_v2_load_messages_page nextOffset semantics)', () {
    test('int nextOffset → more pages', () {
      final r = parsePagination(3);
      expect(r.nextOffset, 3);
      expect(r.reachedOldest, isFalse);
    });

    test('null nextOffset → oldest reached', () {
      final r = parsePagination(null);
      expect(r.nextOffset, isNull);
      expect(r.reachedOldest, isTrue);
    });

    test('non-int payload treated as end', () {
      expect(parsePagination('x').reachedOldest, isTrue);
    });
  });

  group('streamSchemeFor (/api/protocol scheme mapping)', () {
    test('pdf → pdfstream', () => expect(streamSchemeFor('pdf'), 'pdfstream'));
    test('audio/video → filestream', () {
      expect(streamSchemeFor('audio'), 'filestream');
      expect(streamSchemeFor('video'), 'filestream');
    });
    test('others → asset', () {
      expect(streamSchemeFor('image'), 'asset');
      expect(streamSchemeFor('markdown'), 'asset');
    });
  });
}
