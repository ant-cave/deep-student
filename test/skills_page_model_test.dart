import 'package:flutter_test/flutter_test.dart';
import 'package:ds_flutter_client/app/skills_page_model.dart';

void main() {
  group('parseSkillFrontmatter', () {
    test('extracts name and description', () {
      const md = '''
---
name: My Skill
description: "Does things well"
other: ignored
---
# body
''';
      final meta = parseSkillFrontmatter(md);
      expect(meta['name'], 'My Skill');
      expect(meta['description'], 'Does things well');
    });

    test('non-frontmatter → empty', () {
      expect(parseSkillFrontmatter('no yaml here'), isEmpty);
      expect(parseSkillFrontmatter(''), isEmpty);
    });

    test('unterminated frontmatter tolerated', () {
      final meta = parseSkillFrontmatter('---\nname: x\n');
      expect(meta['name'], 'x');
    });
  });

  group('SkillEntry', () {
    test('fromMarkdown uses dirName fallback', () {
      final s = SkillEntry.fromMarkdown('dir1', '/p/dir1', '# no fm', source: 'global');
      expect(s.id, 'dir1');
      expect(s.name, 'dir1');
      expect(s.loaded, isFalse);
      final s2 = SkillEntry.fromMarkdown('dir2', '/p', '---\nname: Real\n---\nbody', source: 'global');
      expect(s2.name, 'Real');
      expect(s2.loaded, isTrue);
    });

    test('declarative json', () {
      final s = SkillEntry.declarative({'id': 'd1', 'name': 'Declarative', 'description': 'd'});
      expect(s.id, 'd1');
      expect(s.source, 'declarative');
      expect(s.loaded, isTrue);
      // 缺 id 时降级 name
      expect(SkillEntry.declarative({'name': 'n2'}).id, 'n2');
    });
  });

  group('enable overrides', () {
    test('encode/decode roundtrip', () {
      final enc = encodeEnableOverrides({'a': true, 'b': false});
      final dec = decodeEnableOverrides(enc);
      expect(dec['a'], isTrue);
      expect(dec['b'], isFalse);
    });

    test('decode garbage → empty', () {
      expect(decodeEnableOverrides(null), isEmpty);
      expect(decodeEnableOverrides(''), isEmpty);
      expect(decodeEnableOverrides('not json'), isEmpty);
      expect(decodeEnableOverrides('[1,2]'), isEmpty);
    });
  });

  group('decodeDeclarativeSkills', () {
    test('list and wrapper forms', () {
      expect(decodeDeclarativeSkills([{'id': 'x'}]), hasLength(1));
      expect(decodeDeclarativeSkills({'assets': [{'id': 'y'}]}), hasLength(1));
      expect(decodeDeclarativeSkills(null), isEmpty);
      // 缺 id 缺 name 的过滤掉
      expect(decodeDeclarativeSkills([{'path': '/p'}]), isEmpty);
    });
  });
}
