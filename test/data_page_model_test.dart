import 'package:flutter_test/flutter_test.dart';
import 'package:ds_flutter_client/app/data_page_model.dart';

BackupEntry mk(Map<String, Object?> over) {
  final base = <String, Object?>{
    'path': '/backups/b1.zip',
    'created_at': '2026-12-05T00:00:00Z',
    'size': 2048,
    'backup_type': 'full',
    'recovery_kind': 'zip',
    'restorable': true,
    'databases': ['main'],
  };
  base.addAll(over);
  return BackupEntry.fromJson(base);
}

void main() {
  group('decodeBackupList', () {
    test('list form', () {
      final l = decodeBackupList([
        {'path': '/a', 'created_at': 't', 'size': 1, 'restorable': true},
      ]);
      expect(l, hasLength(1));
      expect(l.single.fileName, 'a');
    });

    test('wrapper {backups:[]} form', () {
      final l = decodeBackupList({'backups': [{'path': '/b'}]});
      expect(l, hasLength(1));
    });

    test('invalid → empty, missing path filtered', () {
      expect(decodeBackupList(null), isEmpty);
      expect(decodeBackupList([{'size': 1}]), isEmpty);
    });
  });

  group('BackupEntry', () {
    test('fields parsed', () {
      final b = mk({});
      expect(b.size, 2048);
      expect(b.backupType, 'full');
      expect(b.restorable, isTrue);
      expect(b.databases, ['main']);
      expect(b.fileName, 'b1.zip');
    });

    test('size non-int → 0', () {
      expect(mk({'size': 'x'}).size, 0);
    });
  });

  group('DbHealth', () {
    test('decodeDbHealth', () {
      final h = decodeDbHealth({
        'overall_healthy': true,
        'total_databases': 5,
        'uninitialized_count': 1,
        'has_pending_migrations': false,
        'checked_at': 'now',
      });
      expect(h, isNotNull);
      expect(h!.overallHealthy, isTrue);
      expect(h.totalDatabases, 5);
      expect(h.uninitializedCount, 1);
      expect(decodeDbHealth('nope'), isNull);
    });
  });

  group('BackupJobStart', () {
    test('decode', () {
      final j = decodeBackupJobStart({'job_id': 'j1', 'kind': 'full'});
      expect(j!.jobId, 'j1');
      expect(decodeBackupJobStart(null), isNull);
    });
  });

  group('formatBytes', () {
    test('units', () {
      expect(formatBytes(512), '512 B');
      expect(formatBytes(2048), '2.0 KB');
      expect(formatBytes(3 * 1024 * 1024), '3.0 MB');
      expect(formatBytes(5 * 1024 * 1024 * 1024), '5.00 GB');
    });
  });
}
