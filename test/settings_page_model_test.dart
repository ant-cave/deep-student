import 'package:flutter_test/flutter_test.dart';
import 'package:ds_flutter_client/app/settings_page_model.dart';

void main() {
  group('normalizeHostUrl', () {
    test('full ws url passes through', () {
      expect(normalizeHostUrl('ws://192.168.1.5:1428/api/ws'),
          'ws://192.168.1.5:1428/api/ws');
      expect(normalizeHostUrl('wss://example.com/api/ws'),
          'wss://example.com/api/ws');
    });

    test('host:port gets default path', () {
      expect(normalizeHostUrl('192.168.1.5:1428'),
          'ws://192.168.1.5:1428/api/ws');
      expect(normalizeHostUrl('ws://10.0.0.1:1428'),
          'ws://10.0.0.1:1428/api/ws');
    });

    test('missing scheme defaults to ws', () {
      expect(normalizeHostUrl('host:123/api/ws'), 'ws://host:123/api/ws');
    });

    test('trailing slash handled', () {
      expect(normalizeHostUrl('ws://h:1/'), 'ws://h:1/api/ws');
    });

    test('invalid → null', () {
      expect(normalizeHostUrl(''), isNull);
      expect(normalizeHostUrl('   '), isNull);
      expect(normalizeHostUrl('://nohost'), isNull);
    });
  });

  group('isValidToken', () {
    test('non-empty valid, whitespace-only invalid', () {
      expect(isValidToken('abc'), isTrue);
      expect(isValidToken(''), isFalse);
      expect(isValidToken('   '), isFalse);
    });
  });

  group('pref keys', () {
    test('stable key names', () {
      expect(kPrefHostUrl, 'ds.host-url');
      expect(kPrefToken, 'ds.web-token');
      expect(kPrefThemeMode, 'ds.theme-mode');
    });
  });
}
