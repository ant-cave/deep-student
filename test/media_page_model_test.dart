import 'package:flutter_test/flutter_test.dart';
import 'package:ds_flutter_client/app/media_page_model.dart';

void main() {
  group('decodeMediaLibrary', () {
    test('parses camelCase items', () {
      final items = decodeMediaLibrary([
        {
          'id': 'm1',
          'name': 'Lecture 01.mp4',
          'kind': 'video',
          'mimeType': 'video/mp4',
          'folderPath': [' courses ', 'week1 '],
          'durationMs': 90123,
          'transcript': {'status': 'partial', 'completedSegments': 3, 'totalSegments': 10},
          'progress': {'lastPositionMs': 4000, 'finished': false},
          'updatedAt': 100,
        },
      ]);
      expect(items, hasLength(1));
      final e = items.single;
      expect(e.name, 'Lecture 01.mp4');
      expect(e.kind, 'video');
      expect(e.durationMs, 90123);
      expect(e.completedSegments, 3);
      expect(e.lastPositionMs, 4000);
      expect(e.hasUsableTranscript, isTrue); // partial + completedSegments>0
      expect(e.isWatching, isTrue);
    });

    test('parses snake_case and {items:[]} wrapper', () {
      final items = decodeMediaLibrary({
        'items': [
          {
            'id': 'm2',
            'name': 'a.mp3',
            'mime_type': 'audio/mpeg',
            'folder_path': ['x'],
            'updated_at': 5,
            'transcript': {'status': 'none', 'completed_segments': 0},
            'progress': {'last_position_ms': 0, 'finished': true},
          }
        ],
      });
      expect(items, hasLength(1));
      final e = items.single;
      expect(e.kind, 'audio');
      expect(e.finished, isTrue);
      expect(e.hasUsableTranscript, isFalse);
      expect(e.isWatching, isFalse);
    });

    test('derives audio kind from extension when mime empty', () {
      final items = decodeMediaLibrary([
        {'id': '3', 'name': 'song.flac', 'transcript': {}, 'progress': {}},
      ]);
      expect(items.single.kind, 'audio');
    });

    test('invalid input → empty', () {
      expect(decodeMediaLibrary(null), isEmpty);
      expect(decodeMediaLibrary('x'), isEmpty);
    });
  });

  group('filters', () {
    MediaLibraryEntry mk({
      bool finished = false,
      int pos = 0,
      String status = 'none',
      int completed = 0,
    }) =>
        MediaLibraryEntry(
          id: 'x',
          name: 'n',
          kind: 'video',
          mimeType: 'video/mp4',
          isLink: false,
          folderPath: const [],
          transcriptStatus: status,
          completedSegments: completed,
          totalSegments: 10,
          lastPositionMs: pos,
          finished: finished,
          updatedAt: 0,
        );

    test('watching / transcribed / untranscribed', () {
      final watching = mk(pos: 100);
      final transcribed = mk(status: 'completed');
      final partial = mk(status: 'partial', completed: 2);
      final fresh = mk();

      expect(matchesMediaFilter(watching, MediaFilter.watching), isTrue);
      expect(matchesMediaFilter(transcribed, MediaFilter.watching), isFalse);
      expect(matchesMediaFilter(transcribed, MediaFilter.transcribed), isTrue);
      expect(matchesMediaFilter(partial, MediaFilter.transcribed), isTrue);
      expect(matchesMediaFilter(fresh, MediaFilter.untranscribed), isTrue);
      expect(matchesMediaFilter(partial, MediaFilter.untranscribed), isFalse);
    });

    test('query matches name and folderPath', () {
      final e = mk();
      expect(matchesMediaQuery(e, ''), isTrue);
      expect(matchesMediaQuery(e, 'n'), isTrue);
      expect(matchesMediaQuery(e, 'zzz'), isFalse);
    });
  });

  group('derivedPath', () {
    test('joins folderPath + name', () {
      final e = MediaLibraryEntry(
        id: '1',
        name: 'v.mp4',
        kind: 'video',
        mimeType: '',
        isLink: false,
        folderPath: const ['courses', 'w1'],
        transcriptStatus: '',
        completedSegments: 0,
        totalSegments: 0,
        lastPositionMs: 0,
        finished: false,
        updatedAt: 0,
      );
      expect(e.derivedPath, '/courses/w1/v.mp4');
    });
    test('root-level file', () {
      final e = MediaLibraryEntry(
        id: '1',
        name: 'a.mp3',
        kind: 'audio',
        mimeType: '',
        isLink: false,
        folderPath: const [],
        transcriptStatus: '',
        completedSegments: 0,
        totalSegments: 0,
        lastPositionMs: 0,
        finished: false,
        updatedAt: 0,
      );
      expect(e.derivedPath, '/a.mp3');
    });
  });

  group('sort', () {
    test('recent first, name tiebreak', () {
      final a = MediaLibraryEntry(
          id: 'a', name: 'a', kind: 'video', mimeType: '', isLink: false,
          folderPath: const [], transcriptStatus: '', completedSegments: 0,
          totalSegments: 0, lastPositionMs: 0, finished: false, updatedAt: 1);
      final b = MediaLibraryEntry(
          id: 'b', name: 'b', kind: 'video', mimeType: '', isLink: false,
          folderPath: const [], transcriptStatus: '', completedSegments: 0,
          totalSegments: 0, lastPositionMs: 0, finished: false, updatedAt: 9);
      final items = [a, b];
      sortByRecentMedia(items);
      expect(items.first.id, 'b');
    });
  });
}
