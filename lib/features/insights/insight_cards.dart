// insight_cards.dart — 洞察卡片 CRUD 数据模型 + 协议解析
// 协议出处（上游只读精读）:
// - contracts/ipc/L15-review-analytics.json（全部 insight_* 命令）:
//   insight_list(status?, limit?, offset?) -> InsightCard[]
//   insight_get(insightId) -> InsightCard | null
//   insight_create_draft(input: InsightDraftInput) -> InsightCard
//   insight_confirm(insightId, edits?: InsightCorrectInput) -> InsightCard
//   insight_correct(insightId, input: InsightCorrectInput) -> InsightCard
//   insight_delete(insightId) -> null
//   insight_record_feedback(insightId, feedback, sessionId?) -> null
//   insight_run_jobs(batchSize?) -> u32
//   insight_list_evidence / insight_list_relations / insight_list_revisions /
//   insight_list_events / insight_add_relation
// - $defs: InsightCard / InsightDraftInput / InsightCorrectInput /
//   InsightStatus(active|cold|archived) / InsightOwnership(self_reported|guided|ai_draft)
//   VerificationState(unverified|verified|contradicted) / InsightRevision /
//   EvidenceKind(chat_message|resource|note|manual) / RelationType
// - 上游 UI: src/features/insights/（卡片列表 + 详情/确认/纠正）
const kInsightStatuses = ['active', 'cold', 'archived'];
const kInsightOwnerships = ['self_reported', 'guided', 'ai_draft'];
const kVerificationStates = ['unverified', 'verified', 'contradicted'];

class InsightCard {
  final String id;
  final String title;
  final String ownership; // self_reported|guided|ai_draft
  final String verificationState; // unverified|verified|contradicted
  final String status; // active|cold|archived
  final int recallCount;
  final int shownCount;
  final int usefulCount;
  final String? lastRecalledAt;
  final String createdAt;
  final String? updatedAt;
  final InsightRevision? currentRevision;

  const InsightCard({
    required this.id,
    required this.title,
    required this.ownership,
    required this.verificationState,
    required this.status,
    required this.recallCount,
    required this.shownCount,
    required this.usefulCount,
    this.lastRecalledAt,
    required this.createdAt,
    this.updatedAt,
    this.currentRevision,
  });

  factory InsightCard.fromJson(Object? j) {
    final m = (j as Map?)?.cast<String, Object?>() ?? const {};
    return InsightCard(
      id: (m['id'] ?? '') as String,
      title: (m['title'] ?? '') as String,
      ownership: (m['ownership'] ?? 'self_reported') as String,
      verificationState: (m['verification_state'] ?? 'unverified') as String,
      status: (m['status'] ?? 'active') as String,
      recallCount: (m['recall_count'] ?? 0) as int,
      shownCount: (m['shown_count'] ?? 0) as int,
      usefulCount: (m['useful_count'] ?? 0) as int,
      lastRecalledAt: m['last_recalled_at'] as String?,
      createdAt: (m['created_at'] ?? '') as String,
      updatedAt: m['updated_at'] as String?,
      currentRevision: m['current_revision'] != null
          ? InsightRevision.fromJson(m['current_revision'])
          : null,
    );
  }

  Map<String, Object?> toJson() => {
        'id': id, 'title': title, 'ownership': ownership,
        'verification_state': verificationState, 'status': status,
        'recall_count': recallCount, 'shown_count': shownCount,
        'useful_count': usefulCount,
        'last_recalled_at': lastRecalledAt,
        'created_at': createdAt, 'updated_at': updatedAt,
        'current_revision': currentRevision?.toJson(),
      };

  /// 详情页可用字段（current_revision 携带六段正文）
  String? section(String key) => currentRevision == null
      ? null
      : switch (key) {
          'situation' => currentRevision!.situation,
          'stuck_point' => currentRevision!.stuckPoint,
          'turning_point' => currentRevision!.turningPoint,
          'rule' => currentRevision!.rule,
          'validity_conditions' => currentRevision!.validityConditions,
          _ => null,
        };
}

class InsightRevision {
  final String id;
  final String insightId;
  final String situation;
  final String stuckPoint;
  final String turningPoint;
  final String rule;
  final String validityConditions;
  final List<String> hypotheticalQueries;
  final String? editNote;
  final String createdAt;

  const InsightRevision({
    required this.id,
    required this.insightId,
    required this.situation,
    required this.stuckPoint,
    required this.turningPoint,
    required this.rule,
    required this.validityConditions,
    required this.hypotheticalQueries,
    this.editNote,
    required this.createdAt,
  });

  factory InsightRevision.fromJson(Object? j) {
    final m = (j as Map?)?.cast<String, Object?>() ?? const {};
    return InsightRevision(
      id: (m['id'] ?? '') as String,
      insightId: (m['insight_id'] ?? '') as String,
      situation: (m['situation'] ?? '') as String,
      stuckPoint: (m['stuck_point'] ?? '') as String,
      turningPoint: (m['turning_point'] ?? '') as String,
      rule: (m['rule'] ?? '') as String,
      validityConditions: (m['validity_conditions'] ?? '') as String,
      hypotheticalQueries: ((m['hypothetical_queries'] as List?) ?? const [])
          .map((e) => e is String ? e : '$e')
          .toList(),
      editNote: m['edit_note'] as String?,
      createdAt: (m['created_at'] ?? '') as String,
    );
  }

  Map<String, Object?> toJson() => {
        'id': id, 'insight_id': insightId, 'situation': situation,
        'stuck_point': stuckPoint, 'turning_point': turningPoint,
        'rule': rule, 'validity_conditions': validityConditions,
        'hypothetical_queries': hypotheticalQueries,
        'edit_note': editNote, 'created_at': createdAt,
      };
}

/// InsightDraftInput（全部 required）
class InsightDraftInput {
  final String title;
  final String situation;
  final String stuckPoint;
  final String turningPoint;
  final String rule;
  final String validityConditions;
  final String ownership; // self_reported|guided|ai_draft
  final List<Map<String, Object?>> evidence; // InsightEvidenceInput[]

  const InsightDraftInput({
    required this.title,
    required this.situation,
    required this.stuckPoint,
    required this.turningPoint,
    required this.rule,
    required this.validityConditions,
    required this.ownership,
    this.evidence = const [],
  });

  Map<String, Object?> toJson() => {
        'title': title, 'situation': situation, 'stuck_point': stuckPoint,
        'turning_point': turningPoint, 'rule': rule,
        'validity_conditions': validityConditions, 'ownership': ownership,
        'evidence': evidence,
      };

  /// 手动证据项（EvidenceKind: manual）
  /// InsightEvidenceInput required: kind + quote_snapshot（L15 \$defs）
  static Map<String, Object?> manualEvidence(String speaker, String quote) =>
      {'kind': 'manual', 'speaker': speaker, 'quote_snapshot': quote};
}

/// InsightCorrectInput（全 optional）
Map<String, Object?> buildCorrectInput({
  String? title,
  String? situation,
  String? stuckPoint,
  String? turningPoint,
  String? rule,
  String? validityConditions,
  String? editNote,
}) {
  final m = <String, Object?>{};
  void put(String k, String? v) {
    if (v != null && v.isNotEmpty) m[k] = v;
  }

  put('title', title);
  put('situation', situation);
  put('stuck_point', stuckPoint);
  put('turning_point', turningPoint);
  put('rule', rule);
  put('validity_conditions', validityConditions);
  put('edit_note', editNote);
  return m;
}

List<InsightCard> parseInsightCards(Object? decoded) => (decoded as List? ?? const [])
    .map((e) => InsightCard.fromJson(e))
    .toList();

InsightCard? parseInsightCard(Object? decoded) =>
    decoded is Map ? InsightCard.fromJson(decoded) : null;
