/// B4-2: Flashcards pure model (unit-testable without widgets).
///
/// 命令契约对齐上游（contracts/ipc L15-review-analytics / L16-anki +
/// src/features/flashcards/store/fsrsReviewStore.ts）：
/// - list_anki_library_cards {request:{page,pageSize,includeDecks}} →
///   {items:[AnkiLibraryCard], total, page, pageSize, decks?}
/// - save_anki_cards {request:{cards:[{front,back,tags,fields}]}} →
///   {savedIds, taskId, cardIdMappings, skippedIds, duplicatedIds, failed}
/// - fsrs_get_due {limit} → FsrsDueCard[]
/// - fsrs_enqueue_cards {ankiCardIds} → {enqueued, skipped, enqueuedStateIds, states, reviewCards}
/// - fsrs_rate {cardStateId, rating, durationMs, clientOpId} → {cardState, logId, scheduledDays, dueMs, buriedSiblings}
/// - fsrs_get_stats → FsrsStats
/// - fsrs_preview_intervals {cardStateId} → {intervals:[{rating, intervalText?, dueMs?...}]}
library;

/// 卡库列表一行（AnkiLibraryCard 的客户端子集）。
class LibraryCard {
  final String id;
  final String front;
  final String back;
  final String deckName; // '' = 未分组
  final bool suspended;
  final bool enqueued;
  final bool isDue;
  final String createdAt;

  LibraryCard({
    required this.id,
    required this.front,
    required this.back,
    required this.deckName,
    required this.suspended,
    required this.enqueued,
    required this.isDue,
    required this.createdAt,
  });

  factory LibraryCard.fromJson(Map json) {
    String deckOf() {
      // deck 字段优先（后端列表可能直接给）；否则 fields._deck / extra_fields._deck
      // （上游 LibraryScreen deckFromCard 语义）。
      final d = json['deck'];
      if (d is String && d.trim().isNotEmpty) return d.trim();
      for (final key in const ['fields', 'extra_fields', 'extraFields']) {
        final f = json[key];
        if (f is Map) {
          final dv = f['_deck'];
          if (dv is String && dv.trim().isNotEmpty) return dv.trim();
        }
      }
      return '';
    }

    return LibraryCard(
      id: json['id'] as String? ?? '',
      front: json['front'] as String? ?? '',
      back: json['back'] as String? ?? '',
      deckName: deckOf(),
      suspended: json['suspended'] == true,
      enqueued: json['enqueued'] == true,
      isDue: json['isDue'] == true,
      createdAt: json['created_at'] as String? ?? json['createdAt'] as String? ?? '',
    );
  }
}

/// 卡组计数（AnkiLibraryDeckCount）。
class DeckCount {
  final String name;
  final int all;
  final int due;
  final int newCount;
  final int notEnqueued;

  DeckCount({
    required this.name,
    required this.all,
    required this.due,
    required this.newCount,
    required this.notEnqueued,
  });

  factory DeckCount.fromJson(Map json) => DeckCount(
        name: json['name'] as String? ?? '',
        all: _int(json['all']),
        due: _int(json['due']),
        newCount: _int(json['new'] ?? json['newCount']),
        notEnqueued: _int(json['notEnqueued'] ?? json['not_enqueued']),
      );

  static int _int(Object? v) => v is int ? v : 0;
}

/// 卡库列表响应。
class LibraryListResponse {
  final List<LibraryCard> items;
  final int total;
  final List<DeckCount> decks;

  LibraryListResponse({
    required this.items,
    required this.total,
    required this.decks,
  });

  factory LibraryListResponse.fromJson(Map json) => LibraryListResponse(
        items: (json['items'] as List? ?? [])
            .whereType<Map>()
            .map(LibraryCard.fromJson)
            .toList(),
        total: json['total'] is int ? json['total'] as int : 0,
        decks: (json['decks'] as List? ?? [])
            .whereType<Map>()
            .map(DeckCount.fromJson)
            .toList(),
      );
}

/// 复习卡（fsrs_get_due / fsrs_enqueue_cards 返回的卡，映射 mapFsrsRow 语义）。
class ReviewCard {
  final String id; // fsrs_card_states.id（评分用 cardStateId）
  final String ankiCardId;
  final String front;
  final String back;
  final bool suspended;

  ReviewCard({
    required this.id,
    required this.ankiCardId,
    required this.front,
    required this.back,
    required this.suspended,
  });

  factory ReviewCard.fromJson(Map json) {
    // id 优先；fsrs_enqueue_cards 的 reviewCards 行可能叫 ankiCardId + stateId。
    final id = (json['id'] as String?)?.trim() ??
        (json['stateId'] as String?)?.trim() ??
        '';
    final anki = (json['ankiCardId'] as String?)?.trim() ??
        (json['anki_card_id'] as String?)?.trim() ??
        '';
    String? alias(List<String> keys) {
      for (final k in keys) {
        final v = json[k];
        if (v is String) return v;
      }
      return null;
    }

    return ReviewCard(
      id: id,
      ankiCardId: anki,
      front: alias(['front']) ?? '',
      back: alias(['back']) ?? '',
      suspended: json['suspended'] == true,
    );
  }

  bool get hasContent => front.trim().isNotEmpty || back.trim().isNotEmpty;
}

/// fsrs_enqueue_cards 响应解析：states 优先于 reviewCards（上游语义）。
/// 返回 (cards, error)；cards 空且 error 非空表示失败。
({List<ReviewCard> cards, String? error}) parseEnqueueResult(Object? decoded) {
  if (decoded is! Map) return (cards: const [], error: 'invalidEnqueueResponse');
  final statesRaw = decoded['reviewCards'] ?? decoded['states'];
  if (statesRaw is! List) return (cards: const [], error: 'invalidEnqueueResponse');
  if (statesRaw.isEmpty) return (cards: const [], error: 'emptyEnqueueResponse');
  final cards = statesRaw.whereType<Map>().map(ReviewCard.fromJson).toList();
  for (final c in cards) {
    if (c.id.isEmpty || !c.hasContent) {
      return (cards: const [], error: 'invalidReviewState');
    }
  }
  return (cards: cards, error: null);
}

/// fsrs_rate 响应解析。
({String? logId, int? dueMs, double? scheduledDays, String? error})
    parseRateResult(Object? decoded) {
  if (decoded is! Map) return (logId: null, dueMs: null, scheduledDays: null, error: 'invalidRateResponse');
  final logId = (decoded['logId'] ?? decoded['log_id']) as String?;
  if (logId == null || logId.trim().isEmpty) {
    return (logId: null, dueMs: null, scheduledDays: null, error: 'invalidRateLogId');
  }
  final dueMs = decoded['dueMs'] ?? decoded['due_ms'];
  final sd = decoded['scheduledDays'] ?? decoded['scheduled_days'];
  return (
    logId: logId,
    dueMs: dueMs is int ? dueMs : null,
    scheduledDays: sd is num ? sd.toDouble() : null,
    error: null,
  );
}

/// FSRS 评分档位（上游 FsrsRating 1|2|3|4；Again/Hard/Good/Easy）。
/// (rating, 标签)
const fsrsRatingLabels = <(int, String)>[
  (1, '重来'),
  (2, '困难'),
  (3, '良好'),
  (4, '简单'),
];
