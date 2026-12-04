import 'dart:async';
import 'dart:convert';

/// Backend block-level event, 1:1 with upstream
/// `src/features/chat/core/middleware/eventBridge.ts` `BackendEvent`.
///
/// Delivered as emit-js frames on channel `chat_v2_event_<sessionId>`
/// (payload: {sequenceId, type, phase, blockId, chunk, ...}).
class BackendEvent {
  final String? sessionId;
  final String type;
  final String phase; // start | chunk | end | error
  final String? messageId;
  final String? blockId;
  final String? blockType;
  final String? chunk;
  final Object? result;
  final String? error;
  final Object? payload;
  final int? sequenceId;
  final String? variantId;

  const BackendEvent({
    this.sessionId,
    required this.type,
    required this.phase,
    this.messageId,
    this.blockId,
    this.blockType,
    this.chunk,
    this.result,
    this.error,
    this.payload,
    this.sequenceId,
    this.variantId,
  });

  /// Parse an emit-js payload. Returns null for non-map / invalid payloads.
  static BackendEvent? tryParse(Object? raw) {
    Object? json = raw;
    if (json is String) {
      try {
        json = jsonDecode(json);
      } catch (_) {
        return null;
      }
    }
    if (json is! Map) return null;
    final type = json['type'];
    final phase = json['phase'];
    if (type is! String || phase is! String) return null;
    return BackendEvent(
      sessionId: json['sessionId'] is String ? json['sessionId'] as String : null,
      type: type,
      phase: phase,
      messageId: json['messageId'] is String ? json['messageId'] as String : null,
      blockId: json['blockId'] is String ? json['blockId'] as String : null,
      blockType: json['blockType'] is String ? json['blockType'] as String : null,
      chunk: json['chunk'] is String ? json['chunk'] as String : null,
      result: json['result'],
      error: json['error'] is String ? json['error'] as String : null,
      payload: json['payload'],
      sequenceId: json['sequenceId'] is int ? json['sequenceId'] as int : null,
      variantId: json['variantId'] is String ? json['variantId'] as String : null,
    );
  }

  @override
  String toString() =>
      'BackendEvent(seq=$sequenceId type=$type phase=$phase block=$blockId chunk=${chunk?.length})';
}

/// Sequence-aware event pipeline, mirroring upstream
/// `handleBackendEventWithSequence` (eventBridge.ts L546-790):
///
/// - dedup by processed-id set + floor (L271-301, prune keeps numeric order)
/// - no sequenceId → process directly (backward compat)
/// - first event must be a `start` (otherwise buffered, L596-611)
/// - first accepted start records the baseline (P1, L613-626)
/// - late events below baseline are processed without advancing the cursor
/// - expired events (≤ last, ≥ baseline) are dropped
/// - in-order event processed then drains the pending buffer
/// - future events buffered; buffer full (100) or gap timeout (3000ms) →
///   `skipGapAndFlush` (sorted flush)
class EventSequencer {
  /// Upstream constants (core/constants.ts L46-59).
  static const maxBufferSize = 100;
  static const maxProcessedIds = 200;
  static const gapTimeoutMs = 3000;

  int lastSequenceId = -1;
  int initialBaselineSeqId = -1;
  final Map<int, BackendEvent> pendingEvents = {};
  Set<int> processedIds = {};
  int floor = -1;
  Timer? _gapTimer;
  final Duration gapTimeout;

  EventSequencer({this.gapTimeout = const Duration(milliseconds: gapTimeoutMs)});

  bool _isProcessed(int seq) => seq <= floor || processedIds.contains(seq);

  void _markProcessed(int seq) {
    processedIds.add(seq);
    if (processedIds.length > maxProcessedIds) {
      // Upstream P2: prune in numeric order, fold the dropped max into floor.
      final sorted = processedIds.toList()..sort();
      final keepFrom = sorted.length ~/ 2;
      floor = floor > sorted[keepFrom - 1] ? floor : sorted[keepFrom - 1];
      processedIds = sorted.sublist(keepFrom).toSet();
    }
  }

  /// Handle one event; [apply] is called only for events that pass the
  /// sequence pipeline, in the correct order.
  void handle(BackendEvent event, void Function(BackendEvent) apply) {
    final seq = event.sequenceId;

    // Dedup (upstream L574-584).
    if (seq != null && _isProcessed(seq)) return;

    // No sequenceId → process directly (upstream L601-610).
    if (seq == null) {
      apply(event);
      return;
    }

    // First event: a start must be accepted regardless of its sequence value
    // so the block can be created before any chunk (upstream L596-626).
    if (lastSequenceId == -1) {
      if (event.phase != 'start') {
        pendingEvents[seq] = event;
        _ensureGapTimer(apply);
        return;
      }
      initialBaselineSeqId = seq;
      _markProcessed(seq);
      apply(event);
      lastSequenceId = seq;
      _drain(apply);
      return;
    }

    // Expired event (upstream L632-656).
    if (seq <= lastSequenceId) {
      if (seq < initialBaselineSeqId) {
        // Pre-baseline late event: process without advancing the cursor.
        _markProcessed(seq);
        apply(event);
      }
      return;
    }

    // Expected next event.
    if (seq == lastSequenceId + 1) {
      _markProcessed(seq);
      apply(event);
      lastSequenceId = seq;
      _drain(apply);
      return;
    }

    // Future (out-of-order) event → buffer; overflow forces a flush.
    if (pendingEvents.length >= maxBufferSize) {
      pendingEvents[seq] = event;
      skipGapAndFlush(apply);
      return;
    }
    pendingEvents[seq] = event;
    _ensureGapTimer(apply);
  }

  void _drain(void Function(BackendEvent) apply) {
    var next = lastSequenceId + 1;
    while (pendingEvents.containsKey(next)) {
      final e = pendingEvents.remove(next)!;
      _markProcessed(next);
      apply(e);
      lastSequenceId = next;
      next++;
    }
    if (pendingEvents.isEmpty) _cancelGapTimer();
  }

  void _ensureGapTimer(void Function(BackendEvent) apply) {
    if (_gapTimer != null) return;
    _gapTimer = Timer(gapTimeout, () {
      _gapTimer = null;
      if (pendingEvents.isNotEmpty) skipGapAndFlush(apply);
    });
  }

  void _cancelGapTimer() {
    _gapTimer?.cancel();
    _gapTimer = null;
  }

  /// Skip the missing range and flush everything buffered, in sequence order
  /// (upstream `skipGapAndFlush`).
  void skipGapAndFlush(void Function(BackendEvent) apply) {
    if (pendingEvents.isEmpty) return;
    final sorted = pendingEvents.keys.toList()..sort();
    _cancelGapTimer();
    for (final seq in sorted) {
      final e = pendingEvents.remove(seq);
      if (e == null) continue;
      _markProcessed(seq);
      apply(e);
      lastSequenceId = seq;
    }
  }

  /// Reset per-stream state (upstream `resetBridgeState`): call when a new
  /// streaming round begins.
  void reset() {
    _cancelGapTimer();
    lastSequenceId = -1;
    initialBaselineSeqId = -1;
    pendingEvents.clear();
    processedIds.clear();
    floor = -1;
  }

  bool get hasPending => pendingEvents.isNotEmpty;
}
