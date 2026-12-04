import 'package:flutter_test/flutter_test.dart';
import 'package:ds_flutter_client/chat/session_title.dart';

void main() {
  group('sessionTitleFromText (upstream sessionTitleFromText.ts 1:1)', () {
    test('plain text passes through', () {
      expect(sessionTitleFromText('帮我写一份周报'), '帮我写一份周报');
    });

    test('strips leading/trailing ASCII punctuation', () {
      expect(sessionTitleFromText('"hello world"?'), 'hello world');
      expect(sessionTitleFromText('...你好!!!'), '你好');
    });

    test('strips leading/trailing CJK punctuation', () {
      expect(sessionTitleFromText('「机器学习入门」'), '机器学习入门');
      expect(sessionTitleFromText('……总结。'), '总结');
    });

    test('collapses whitespace', () {
      expect(sessionTitleFromText('  a   b\tc\n d '), 'a b c d');
    });

    test('truncates to 20 chars', () {
      final long = 'a' * 30;
      expect(sessionTitleFromText(long), 'a' * 20);
      final cjk = '汉字测试' * 8; // 32 chars
      expect(sessionTitleFromText(cjk)!.length, 20);
    });

    test('punctuation-only input returns null', () {
      expect(sessionTitleFromText('。。。！！！'), null);
      expect(sessionTitleFromText('   '), null);
      expect(sessionTitleFromText(''), null);
      expect(sessionTitleFromText(null), null);
    });

    test('internal punctuation preserved', () {
      expect(sessionTitleFromText('Q1:收入-成本?分析'), 'Q1:收入-成本?分析');
    });
  });
}
