import 'package:flutter_test/flutter_test.dart';
import 'package:ds_flutter_client/chat/events.dart';

BackendEvent ev({
  int? seq,
  String type = 'content',
  String phase = 'chunk',
  String? blockId,
  String? chunk,
  String? messageId,
}) =>
    BackendEvent(
      type: type,
      phase: phase,
      sequenceId: seq,
      blockId: blockId,
      chunk: chunk,
      messageId: messageId,
      sessionId: 's1',
    );

void main() {
  group('BackendEvent.tryParse', () {
    test('parses emit-js payload map', () {
      final e = BackendEvent.tryParse({
        'sequenceId': 3,
        'type': 'content',
        'phase': 'chunk',
        'blockId': 'b1',
        'chunk': '你',
        'messageId': 'm1',
      });
      expect(e, isNotNull);
      expect(e!.sequenceId, 3);
      expect(e.type, 'content');
      expect(e.phase, 'chunk');
      expect(e.blockId, 'b1');
      expect(e.chunk, '你');
    });

    test('parses JSON string payload', () {
      final e = BackendEvent.tryParse(
          '{"type":"content","phase":"start","messageId":"m1","sequenceId":0}');
      expect(e, isNotNull);
      expect(e!.phase, 'start');
    });

    test('returns null for invalid payloads', () {
      expect(BackendEvent.tryParse(null), isNull);
      expect(BackendEvent.tryParse(42), isNull);
      expect(BackendEvent.tryParse('not json'), isNull);
      expect(BackendEvent.tryParse({'foo': 1}), isNull);
    });
  });

  group('EventSequencer (mirrors upstream handleBackendEventWithSequence)', () {
    test('in-order events pass through', () {
      final seq = EventSequencer();
      final out = <int>[];
      for (var i = 0; i < 5; i++) {
        seq.handle(ev(seq: i, phase: i == 0 ? 'start' : 'chunk'), (e) => out.add(e.sequenceId!));
      }
      expect(out, [0, 1, 2, 3, 4]);
      expect(seq.hasPending, isFalse);
    });

    test('duplicate events are dropped (dedup)', () {
      final seq = EventSequencer();
      final out = <int>[];
      seq.handle(ev(seq: 0, phase: 'start'), (e) => out.add(e.sequenceId!));
      seq.handle(ev(seq: 1), (e) => out.add(e.sequenceId!));
      seq.handle(ev(seq: 1), (e) => out.add(e.sequenceId!)); // duplicate
      seq.handle(ev(seq: 2), (e) => out.add(e.sequenceId!));
      seq.handle(ev(seq: 0), (e) => out.add(e.sequenceId!)); // duplicate
      expect(out, [0, 1, 2]);
    });

    test('out-of-order events are buffered until the gap fills', () {
      final seq = EventSequencer();
      final out = <int>[];
      seq.handle(ev(seq: 0, phase: 'start'), (e) => out.add(e.sequenceId!));
      seq.handle(ev(seq: 2), (e) => out.add(e.sequenceId!)); // buffered
      seq.handle(ev(seq: 4), (e) => out.add(e.sequenceId!)); // buffered
      expect(out, [0]);
      seq.handle(ev(seq: 1), (e) => out.add(e.sequenceId!)); // drains 1,2
      seq.handle(ev(seq: 3), (e) => out.add(e.sequenceId!)); // drains 3,4
      expect(out, [0, 1, 2, 3, 4]);
    });

    test('gap timeout flushes buffered events in order', () async {
      final seq = EventSequencer(gapTimeout: const Duration(milliseconds: 50));
      final out = <int>[];
      seq.handle(ev(seq: 0, phase: 'start'), (e) => out.add(e.sequenceId!));
      seq.handle(ev(seq: 5), (e) => out.add(e.sequenceId!)); // gap 1-4 missing
      expect(out, [0]);
      await Future.delayed(const Duration(milliseconds: 120));
      expect(out, [0, 5]); // skipGapAndFlush
      expect(seq.hasPending, isFalse);
    });

    test('expired events below baseline are processed (P1 late events)', () {
      final seq = EventSequencer();
      final out = <int>[];
      seq.handle(ev(seq: 7, phase: 'start'), (e) => out.add(e.sequenceId!));
      expect(seq.initialBaselineSeqId, 7);
      seq.handle(ev(seq: 6), (e) => out.add(e.sequenceId!)); // pre-baseline late
      expect(out, [7, 6]);
      seq.handle(ev(seq: 7), (e) => out.add(e.sequenceId!)); // duplicate of baseline
      expect(out, [7, 6]);
      seq.handle(ev(seq: 5), (e) => out.add(e.sequenceId!)); // pre-baseline, never seen → processed
      expect(out, [7, 6, 5]);
    });

    test('first event must be start; chunks before start are buffered', () {
      final seq = EventSequencer();
      final out = <BackendEvent>[];
      seq.handle(ev(seq: 1, phase: 'chunk', chunk: 'x'), out.add);
      expect(out, isEmpty); // buffered, waiting for start
      seq.handle(ev(seq: 0, phase: 'start', messageId: 'm'), out.add);
      expect(out.length, 2); // start then chunk
      expect(out[0].phase, 'start');
    });

    test('events without sequenceId pass through directly', () {
      final seq = EventSequencer();
      final out = <String>[];
      seq.handle(ev(phase: 'start', messageId: 'm'), (e) => out.add(e.phase));
      seq.handle(ev(phase: 'chunk'), (e) => out.add(e.phase));
      expect(out, ['start', 'chunk']);
    });

    test('buffer overflow (100) forces flush', () {
      final seq = EventSequencer();
      final out = <int>[];
      seq.handle(ev(seq: 0, phase: 'start'), (e) => out.add(e.sequenceId!));
      for (var i = 2; i <= 102; i++) {
        seq.handle(ev(seq: i), (e) => out.add(e.sequenceId!));
      }
      expect(out.length, 102); // 0 + flushed 2..102; // start + forced flush of all buffered
      expect(seq.hasPending, isFalse);
    });

    test('reset clears per-stream state', () {
      final seq = EventSequencer();
      final out = <int>[];
      seq.handle(ev(seq: 0, phase: 'start'), (e) => out.add(e.sequenceId!));
      seq.handle(ev(seq: 1), (e) => out.add(e.sequenceId!));
      seq.reset();
      expect(seq.lastSequenceId, -1);
      seq.handle(ev(seq: 0, phase: 'start'), (e) => out.add(e.sequenceId!));
      expect(out, [0, 1, 0]); // accepted again after reset
    });
  });
}
