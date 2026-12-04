import 'package:flutter_test/flutter_test.dart';
import 'package:ds_flutter_client/app/learning_hub_model.dart';

void main() {
  group('DstuNode.fromJson', () {
    test('parses full backend node', () {
      final n = DstuNode.fromJson({
        'id': 'note_abc',
        'path': '/高考复习/函数/note_abc',
        'name': '函数笔记',
        'type': 'note',
        'size': 123,
        'createdAt': 1000,
        'updatedAt': 2000,
        'previewType': 'markdown',
      });
      expect(n.id, 'note_abc');
      expect(n.isFolder, isFalse);
      expect(n.previewType, 'markdown');
      expect(n.updatedAt, 2000);
    });

    test('folder node flags', () {
      final n = DstuNode.fromJson({'id': 'f1', 'path': '/a', 'name': 'a', 'type': 'folder', 'childCount': 3});
      expect(n.isFolder, isTrue);
      expect(n.childCount, 3);
    });

    test('previewType derived from extension when absent', () {
      expect(DstuNode.fromJson({'id': 'x', 'path': '/x.pdf', 'name': 'x.pdf', 'type': 'file'}).previewType, 'pdf');
      expect(DstuNode.fromJson({'id': 'x', 'path': '/.mp4', 'name': 'a.MP4', 'type': 'file'}).previewType, 'video');
      expect(DstuNode.fromJson({'id': 'x', 'path': '/y.png', 'name': 'y.png', 'type': 'image'}).previewType, 'image');
      expect(DstuNode.fromJson({'id': 'x', 'path': '/n.md', 'name': 'n.md', 'type': 'note'}).previewType, 'markdown');
      expect(DstuNode.fromJson({'id': 'x', 'path': '/z.xyz', 'name': 'z.xyz', 'type': 'file'}).previewType, '');
    });

    test('missing fields fall back safely', () {
      final n = DstuNode.fromJson({});
      expect(n.id, '');
      expect(n.type, 'file');
      expect(n.updatedAt, 0);
      expect(n.isFolder, isFalse);
    });
  });

  group('compareFinderEntries', () {
    test('folders first, then updatedAt desc', () {
      final f1 = DstuNode(id: 'f', path: '/f', name: 'f', type: 'folder', createdAt: 0, updatedAt: 1, previewType: '');
      final n1 = DstuNode(id: 'n1', path: '/n1', name: 'n1', type: 'file', createdAt: 0, updatedAt: 100, previewType: '');
      final n2 = DstuNode(id: 'n2', path: '/n2', name: 'n2', type: 'file', createdAt: 0, updatedAt: 300, previewType: '');
      final list = [n1, f1, n2]..sort(compareFinderEntries);
      expect(list.map((e) => e.id).toList(), ['f', 'n2', 'n1']);
    });
  });

  group('parsePagination', () {
    test('int nextOffset continues paging', () {
      final r = parsePagination(20);
      expect(r.nextOffset, 20);
      expect(r.reachedOldest, isFalse);
    });
    test('null nextOffset means oldest reached', () {
      final r = parsePagination(null);
      expect(r.nextOffset, isNull);
      expect(r.reachedOldest, isTrue);
    });
    test('non-int values treated as null', () {
      final r = parsePagination('x');
      expect(r.reachedOldest, isTrue);
    });
  });

  group('streamSchemeFor', () {
    test('maps preview types to protocol schemes', () {
      expect(streamSchemeFor('pdf'), 'pdfstream');
      expect(streamSchemeFor('video'), 'filestream');
      expect(streamSchemeFor('audio'), 'filestream');
      expect(streamSchemeFor('image'), 'asset');
      expect(streamSchemeFor('markdown'), 'asset');
    });
  });
}
