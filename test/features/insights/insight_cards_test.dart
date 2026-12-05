// insight_cards_test.dart — 洞察卡片模型单测
import 'package:flutter_test/flutter_test.dart';
import 'package:ds_flutter_client/features/insights/insight_cards.dart';

InsightCard card({
  String id = 'i1',
  String title = '错题规律',
  String ownership = 'ai_draft',
  String verification = 'unverified',
  String status = 'active',
  InsightRevision? rev,
}) =>
    InsightCard(
      id: id,
      title: title,
      ownership: ownership,
      verificationState: verification,
      status: status,
      recallCount: 3,
      shownCount: 5,
      usefulCount: 2,
      createdAt: '2026-01-01T00:00:00Z',
      currentRevision: rev,
    );

InsightRevision rev() => const InsightRevision(
      id: 'r1',
      insightId: 'i1',
      situation: '做压轴题',
      stuckPoint: '找不到突破口',
      turningPoint: '画辅助线',
      rule: '见中点想中位线',
      validityConditions: '几何题',
      hypotheticalQueries: ['中位线', '辅助线'],
      createdAt: '2026-01-01T00:00:00Z',
    );

void main() {
  group('解析 InsightCard（L15 defs）', () {
    test('全字段', () {
      final c = InsightCard.fromJson({
        'id': 'x',
        'title': 'T',
        'ownership': 'guided',
        'verification_state': 'verified',
        'status': 'cold',
        'recall_count': 1,
        'shown_count': 2,
        'useful_count': 3,
        'last_recalled_at': '2026-02-01T00:00:00Z',
        'created_at': '2026-01-01T00:00:00Z',
        'updated_at': null,
        'current_revision': null,
      });
      expect(c.ownership, 'guided');
      expect(c.verificationState, 'verified');
      expect(c.status, 'cold');
      expect(c.recallCount, 1);
    });
    test('嵌套 current_revision', () {
      final c = card(rev: rev());
      expect(c.currentRevision!.rule, '见中点想中位线');
      expect(c.section('rule'), '见中点想中位线');
      expect(c.section('stuck_point'), '找不到突破口');
      expect(c.section('nonexistent'), null);
    });
    test('parseInsightCards 容错', () {
      expect(parseInsightCards(null), isEmpty);
      expect(parseInsightCards([card().toJson()]).single.id, 'i1');
      expect(parseInsightCard(null), isNull);
    });
    test('InsightRevision roundtrip', () {
      final r = rev();
      final j = r.toJson();
      final r2 = InsightRevision.fromJson(j);
      expect(r2.rule, r.rule);
      expect(r2.hypotheticalQueries, r.hypotheticalQueries);
    });
  });

  group('InsightDraftInput / InsightCorrectInput', () {
    test('draft toJson 全 required 字段', () {
      final d = InsightDraftInput(
        title: 't', situation: 's', stuckPoint: 'k', turningPoint: 'p',
        rule: 'r', validityConditions: 'v', ownership: 'ai_draft',
        evidence: [InsightDraftInput.manualEvidence('我', '原话')],
      );
      final j = d.toJson();
      expect(j.keys, containsAll(['title', 'situation', 'stuck_point',
          'turning_point', 'rule', 'validity_conditions', 'ownership', 'evidence']));
      expect((j['evidence'] as List).single['kind'], 'manual');
    });
    test('correct input 只带非空项（全 optional）', () {
      final m = buildCorrectInput(rule: '新规则', editNote: '修正');
      expect(m, {'rule': '新规则', 'edit_note': '修正'});
      expect(buildCorrectInput(), isEmpty);
    });
  });

  group('枚举白名单（L15 defs）', () {
    test('常量与契约一致', () {
      expect(kInsightStatuses, ['active', 'cold', 'archived']);
      expect(kInsightOwnerships, ['self_reported', 'guided', 'ai_draft']);
      expect(kVerificationStates, ['unverified', 'verified', 'contradicted']);
    });
  });
}
