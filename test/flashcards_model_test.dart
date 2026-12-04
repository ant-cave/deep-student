import 'package:flutter_test/flutter_test.dart';
import 'package:ds_flutter_client/app/flashcards_model.dart';

void main() {
  group('LibraryCard.fromJson', () {
    test('parses deck from top-level deck field', () {
      final c = LibraryCard.fromJson({
        'id': 'card_1', 'front': 'F', 'back': 'B', 'deck': '英语::词汇',
        'suspended': false, 'enqueued': true, 'isDue': true,
      });
      expect(c.deckName, '英语::词汇');
      expect(c.isDue, isTrue);
      expect(c.enqueued, isTrue);
    });

    test('parses deck from fields._deck fallback', () {
      final c = LibraryCard.fromJson({
        'id': 'card_2', 'front': 'F', 'back': 'B',
        'fields': {'_deck': '历史'},
      });
      expect(c.deckName, '历史');
    });

    test('parses deck from extraFields._deck fallback', () {
      final c = LibraryCard.fromJson({
        'id': 'card_3', 'front': 'F', 'back': 'B',
        'extraFields': {'_deck': '生物'},
      });
      expect(c.deckName, '生物');
    });

    test('empty deck for ungrouped card', () {
      final c = LibraryCard.fromJson({'id': 'card_4', 'front': 'F', 'back': 'B'});
      expect(c.deckName, '');
    });
  });

  group('parseEnqueueResult', () {
    test('prefers reviewCards over states', () {
      final r = parseEnqueueResult({
        'states': [{'id': 's1', 'ankiCardId': 'a1'}],
        'reviewCards': [
          {'id': 's2', 'ankiCardId': 'a2', 'front': 'F2', 'back': 'B2'},
        ],
      });
      expect(r.error, isNull);
      expect(r.cards.length, 1);
      expect(r.cards.first.id, 's2');
      expect(r.cards.first.ankiCardId, 'a2');
    });

    test('falls back to states when reviewCards missing', () {
      final r = parseEnqueueResult({
        'states': [
          {'id': 's1', 'ankiCardId': 'a1', 'front': 'F1', 'back': 'B1'},
        ],
      });
      expect(r.error, isNull);
      expect(r.cards.first.id, 's1');
    });

    test('rejects non-map payload', () {
      expect(parseEnqueueResult(null).error, 'invalidEnqueueResponse');
      expect(parseEnqueueResult(42).error, 'invalidEnqueueResponse');
    });

    test('rejects empty states (emptyEnqueueResponse)', () {
      expect(parseEnqueueResult({'states': []}).error, 'emptyEnqueueResponse');
    });

    test('rejects rows without id or content (invalidReviewState)', () {
      expect(
        parseEnqueueResult({
          'states': [{'id': '', 'ankiCardId': 'a', 'front': 'F', 'back': 'B'}],
        }).error,
        'invalidReviewState',
      );
      expect(
        parseEnqueueResult({
          'states': [{'id': 's1', 'ankiCardId': 'a', 'front': '', 'back': ''}],
        }).error,
        'invalidReviewState',
      );
    });
  });

  group('parseRateResult', () {
    test('parses camelCase and snake_case aliases', () {
      final a = parseRateResult({'logId': 'log_1', 'dueMs': 1700000000000, 'scheduledDays': 3.5});
      expect(a.error, isNull);
      expect(a.logId, 'log_1');
      expect(a.dueMs, 1700000000000);
      expect(a.scheduledDays, 3.5);

      final b = parseRateResult({'log_id': 'log_2', 'due_ms': 1, 'scheduled_days': 0});
      expect(b.logId, 'log_2');
      expect(b.dueMs, 1);
      expect(b.scheduledDays, 0);
    });

    test('rejects missing/empty logId (invalidRateLogId)', () {
      expect(parseRateResult({}).error, 'invalidRateLogId');
      expect(parseRateResult({'logId': '  '}).error, 'invalidRateLogId');
      expect(parseRateResult(null).error, 'invalidRateResponse');
    });
  });

  group('DeckCount.fromJson', () {
    test('parses counts with aliases', () {
      final d = DeckCount.fromJson({'name': '英语', 'all': 10, 'due': 3, 'new': 4, 'notEnqueued': 1});
      expect(d.name, '英语');
      expect(d.all, 10);
      expect(d.due, 3);
      expect(d.newCount, 4);
      expect(d.notEnqueued, 1);
    });

    test('defaults missing numbers to 0', () {
      final d = DeckCount.fromJson({'name': ''});
      expect(d.all, 0);
      expect(d.due, 0);
    });
  });

  group('LibraryListResponse.fromJson', () {
    test('parses items and decks', () {
      final r = LibraryListResponse.fromJson({
        'items': [
          {'id': 'c1', 'front': 'F', 'back': 'B'},
        ],
        'total': 1,
        'decks': [
          {'name': 'd1', 'all': 5, 'due': 2, 'new': 1, 'notEnqueued': 0},
        ],
      });
      expect(r.items.length, 1);
      expect(r.total, 1);
      expect(r.decks.length, 1);
      expect(r.decks.first.due, 2);
    });
  });
}
