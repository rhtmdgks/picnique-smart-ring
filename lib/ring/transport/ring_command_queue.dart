// Source: colmi_r02_client/colmi_r02_client/client.py queues (MIT)
// Dual-channel: main 16B (notify V1) + big-data 0xBC (notify V2) — QRing btsnoop R08
//
// Transaction queue: the queued unit is the FULL command lifecycle
// (register listener → clear stale state → write → collect response(s) →
// verify completion → release listener), not just the write. Serializing only
// writes let two same-opcode waiters share one response and let a late
// response from transaction N complete transaction N+1.

import 'dart:async';
import 'dart:collection';

import 'package:flutter/foundation.dart';

import '../codec/big_data_codec.dart';
import '../codec/packet_codec.dart';
import '../ring_protocol_constants.dart';
import 'ring_transport.dart';

/// Execution order = enum index. `connection` (handshake) runs first but the
/// queue never preempts an in-flight transaction, so a running manual
/// measurement is never broken by a handshake enqueue.
enum RingCommandPriority { connection, manual, uiFresh, backgroundSync }

/// Zone key — [RingCommandQueue] reads this as the default priority so
/// facades can set a priority for a whole call tree without plumbing a
/// parameter through every command class.
const Symbol ringCommandPriorityZoneKey = #ringCommandPriority;

class RingCommandException implements Exception {
  RingCommandException(this.code, [this.message]);

  /// Machine-readable cause:
  /// WRITE_FAILED / WRITE_TIMEOUT / RESPONSE_TIMEOUT /
  /// PARTIAL_RESPONSE_TIMEOUT / QUEUE_CLOSED / SESSION_CHANGED
  final String code;
  final String? message;

  @override
  String toString() => 'RingCommandException($code, $message)';
}

/// Multi-packet transaction result — timeout is NOT flattened into a normal
/// list; callers must check [complete] before treating this as a full day.
class PacketCollection {
  const PacketCollection({
    required this.packets,
    required this.complete,
    this.expectedPackets,
  });

  final List<List<int>> packets;

  /// True only when the `done` predicate fired before the timeout.
  final bool complete;

  /// Total packet count advertised by the protocol header, when known.
  final int? expectedPackets;

  int get receivedPackets => packets.length;
}

/// Serializes full BLE transactions on one physical link.
class RingCommandQueue {
  RingCommandQueue(this._transport);

  final RingLinkTransport _transport;

  /// Coordinator-injected escalation hook (stage 3 recovery). Injected as a
  /// callback so the queue never imports repository/coordinator layers.
  void Function()? onReconnectNeeded;

  /// Consecutive same-session timeouts that trigger [onReconnectNeeded].
  static const int reconnectTimeoutThreshold = 3;

  StreamController<List<int>>? _mainFrames;
  final Map<int, List<int>> _latestByOpcode = {};
  final Map<int, int> _latestOpcodeEpoch = {};
  final Map<int, StreamController<List<int>>> _bigDataTagStreams = {};
  final BigDataAssembler _bigDataAssembler = BigDataAssembler();

  StreamSubscription<List<int>>? _mainSub;
  StreamSubscription<List<int>>? _bigDataSub;

  final List<_QueuedTransaction> _pending = [];
  bool _draining = false;
  _QueuedTransaction? _inFlight;
  int _seqCounter = 0;

  /// Bumped on [stopListening] — transactions created in an older session
  /// epoch fail with SESSION_CHANGED instead of consuming new-session frames.
  int _sessionEpoch = 0;

  int _consecutiveTimeouts = 0;

  int? _lastPacketSizeIndicator;

  /// Last 0x2f packet-size byte from ring (btsnoop: `2f f4 …` → 244).
  int? get lastPacketSizeIndicator => _lastPacketSizeIndicator;

  @visibleForTesting
  int get sessionEpoch => _sessionEpoch;

  @visibleForTesting
  int get consecutiveTimeouts => _consecutiveTimeouts;

  /// All validated 16B main notify frames (broadcast).
  Stream<List<int>> get mainFrames {
    startListening();
    return _ensureMainFrames().stream;
  }

  StreamController<List<int>> _ensureMainFrames() {
    return _mainFrames ??= StreamController<List<int>>.broadcast();
  }

  void startListening() {
    _mainSub ??= _transport.notifyMain.listen(_onMainPacket);
    _bigDataSub ??= _transport.notifyBigData.listen(_onBigDataChunk);
  }

  /// Tear down listeners and FAIL every pending/in-flight transaction with
  /// QUEUE_CLOSED. Callers awaiting a queued future must never hang forever.
  Future<void> stopListening() async {
    _sessionEpoch++;
    final closed = RingCommandException('QUEUE_CLOSED', 'stopListening');
    for (final txn in _pending) {
      txn.fail(closed);
    }
    _pending.clear();
    _inFlight?.fail(closed);

    await _mainSub?.cancel();
    await _bigDataSub?.cancel();
    _mainSub = null;
    _bigDataSub = null;
    _bigDataAssembler.reset();
    _latestByOpcode.clear();
    _latestOpcodeEpoch.clear();
    await _mainFrames?.close();
    _mainFrames = null;
    for (final c in _bigDataTagStreams.values) {
      await c.close();
    }
    _bigDataTagStreams.clear();
  }

  /// Filtered view of [mainFrames] for push opcodes (0x69, 0x43, …).
  Stream<List<int>> pushStream(int opcode) {
    return mainFrames.where((p) => (p[0] & 0xff) == opcode);
  }

  void _onMainPacket(List<int> packet) {
    if (packet.length != RingProtocolConstants.packetLength) {
      debugPrint('[RING][main] unexpected length ${packet.length}');
      return;
    }
    if (!PacketCodec.validate(packet)) {
      debugPrint('[RING][main] checksum mismatch');
      return;
    }
    final opcode = packet[0] & 0xff;
    if (packet[0] >= 127) {
      debugPrint('[RING][main] error bit opcode=0x${opcode.toRadixString(16)}');
      return;
    }

    switch (opcode) {
      case RingProtocolConstants.cmdHeartbeat:
        return;
      case RingProtocolConstants.cmdPacketSize:
        _lastPacketSizeIndicator = packet.length > 1 ? packet[1] & 0xff : null;
        return;
    }

    final copy = List<int>.from(packet);
    _latestByOpcode[opcode] = copy;
    _latestOpcodeEpoch[opcode] = _sessionEpoch;
    final hub = _mainFrames;
    if (hub != null && !hub.isClosed) hub.add(copy);
  }

  void clearLatestOpcode(int opcode) {
    _latestByOpcode.remove(opcode);
    _latestOpcodeEpoch.remove(opcode);
  }

  void _onBigDataChunk(List<int> chunk) {
    final frames = _bigDataAssembler.feed(chunk);
    for (final frame in frames) {
      if (frame.isEmpty ||
          (frame[0] & 0xff) != RingProtocolConstants.cmdBigDataV2) {
        continue;
      }
      final tag = frame[1] & 0xff;
      final tagStream = _bigDataTagStreams[tag];
      if (tagStream != null && !tagStream.isClosed) {
        tagStream.add(frame);
      } else if (kDebugMode) {
        debugPrint(
          '[RING][big] tag 0x${tag.toRadixString(16)} len=${frame.length} (no listener)',
        );
      }
    }
  }

  Stream<List<int>> bigDataTagStream(int tag) {
    return _bigDataTagStreams
        .putIfAbsent(tag, () => StreamController<List<int>>.broadcast())
        .stream;
  }

  // ── transaction scheduling ────────────────────────────────────────────

  RingCommandPriority _effectivePriority(RingCommandPriority? explicit) {
    if (explicit != null) return explicit;
    final zoned = Zone.current[ringCommandPriorityZoneKey];
    if (zoned is RingCommandPriority) return zoned;
    return RingCommandPriority.connection;
  }

  /// Queue a full transaction. [body] receives the session epoch captured at
  /// enqueue time and runs alone on the link.
  Future<T> _enqueue<T>({
    required String label,
    required RingCommandPriority? priority,
    required Future<T> Function(int epoch) body,
  }) {
    startListening();
    final txn = _QueuedTransaction<T>(
      seq: _seqCounter++,
      label: label,
      priority: _effectivePriority(priority),
      epoch: _sessionEpoch,
      body: body,
    );
    _insertByPriority(txn);
    unawaited(_drain());
    return txn.completer.future;
  }

  /// Real priority ordering: lower enum index first, FIFO within a priority.
  /// (The old code sorted a `toList()` copy — the queue itself never changed.)
  void _insertByPriority(_QueuedTransaction txn) {
    var index = _pending.length;
    for (var i = 0; i < _pending.length; i++) {
      if (_pending[i].priority.index > txn.priority.index) {
        index = i;
        break;
      }
    }
    _pending.insert(index, txn);
  }

  Future<void> _drain() async {
    if (_draining) return;
    _draining = true;
    try {
      while (_pending.isNotEmpty) {
        final txn = _pending.removeAt(0);
        if (txn.completer.isCompleted) continue; // failed by stopListening
        if (txn.epoch != _sessionEpoch) {
          txn.fail(RingCommandException(
            'SESSION_CHANGED',
            'queued in epoch ${txn.epoch}, now $_sessionEpoch',
          ));
          continue;
        }
        _inFlight = txn;
        try {
          final result = await txn.run();
          txn.complete(result);
          _consecutiveTimeouts = 0;
        } on RingCommandException catch (e) {
          txn.fail(e);
          if (e.code.endsWith('_TIMEOUT')) {
            await _handleTimeout(txn.label, e);
          }
        } catch (e) {
          txn.fail(RingCommandException('WRITE_FAILED', e.toString()));
        } finally {
          _inFlight = null;
        }
      }
    } finally {
      _draining = false;
    }
  }

  /// Staged recovery instead of blind retry:
  /// 1. every timeout — reset opcode cache + big-data assembler,
  /// 2. 2nd consecutive — GATT service rediscovery + notify resubscribe,
  /// 3. [reconnectTimeoutThreshold]th — ask the coordinator to reconnect.
  Future<void> _handleTimeout(String label, RingCommandException e) async {
    _consecutiveTimeouts++;
    debugPrint(
      '[RING][queue] $label ${e.code} — consecutive=$_consecutiveTimeouts',
    );
    _bigDataAssembler.reset();
    _latestByOpcode.clear();
    _latestOpcodeEpoch.clear();

    if (_consecutiveTimeouts == 2 && _transport.isConnected) {
      final ok = await _transport.recoverGattSession();
      debugPrint('[RING][queue] soft GATT recovery → $ok');
      if (ok) {
        // notify streams survive (transport keeps controllers), but rebind
        // our subscriptions in case the transport replaced characteristics.
        await _mainSub?.cancel();
        await _bigDataSub?.cancel();
        _mainSub = _transport.notifyMain.listen(_onMainPacket);
        _bigDataSub = _transport.notifyBigData.listen(_onBigDataChunk);
      }
    }

    if (_consecutiveTimeouts >= reconnectTimeoutThreshold) {
      _consecutiveTimeouts = 0;
      final cb = onReconnectNeeded;
      if (cb != null) {
        debugPrint('[RING][queue] escalate — request coordinator reconnect');
        cb();
      }
    }
  }

  // ── public transaction APIs ───────────────────────────────────────────

  /// Single request/response on the main channel as ONE transaction.
  ///
  /// [allowCached] is opt-in (default **false**): only safe for the connect
  /// burst where the ring proactively pushed the same opcode moments ago.
  Future<List<int>> transact(
    int opcode,
    List<int> packet, {
    Duration timeout = const Duration(seconds: 5),
    bool Function(List<int> packet)? predicate,
    RingCommandPriority? priority,
    bool allowCached = false,
  }) {
    return _enqueue<List<int>>(
      label: 'transact(0x${opcode.toRadixString(16)})',
      priority: priority,
      body: (epoch) async {
        if (allowCached) {
          final cached = _latestByOpcode[opcode];
          if (cached != null &&
              _latestOpcodeEpoch[opcode] == epoch &&
              (predicate == null || predicate(cached))) {
            return List<int>.from(cached);
          }
        }
        clearLatestOpcode(opcode);

        final completer = Completer<List<int>>();
        final sub = _ensureMainFrames().stream.listen((frame) {
          if ((frame[0] & 0xff) != opcode) return;
          if (predicate != null && !predicate(frame)) return;
          if (!completer.isCompleted) completer.complete(List<int>.from(frame));
        });
        try {
          await _write(packet, timeout: timeout);
          return await completer.future.timeout(
            timeout,
            onTimeout: () => throw RingCommandException(
              'RESPONSE_TIMEOUT',
              'opcode 0x${opcode.toRadixString(16)}',
            ),
          );
        } finally {
          await sub.cancel();
        }
      },
    );
  }

  /// Multi-packet request/response (0x43 activity, 0x15 HR …) as ONE
  /// transaction. Returns a [PacketCollection]; a timeout with partial data
  /// yields `complete=false` (never a bare list masquerading as complete),
  /// and a timeout with zero packets throws RESPONSE_TIMEOUT.
  Future<PacketCollection> transactCollect(
    int opcode,
    List<int> packet, {
    required bool Function(List<int> packet, List<List<int>> collected) done,
    int? Function(List<List<int>> collected)? expectedCount,
    Duration timeout = const Duration(seconds: 15),
    RingCommandPriority? priority,
  }) {
    return _enqueue<PacketCollection>(
      label: 'collect(0x${opcode.toRadixString(16)})',
      priority: priority,
      body: (epoch) async {
        clearLatestOpcode(opcode);
        final collected = <List<int>>[];
        final completer = Completer<void>();
        final sub = _ensureMainFrames().stream.listen((frame) {
          if ((frame[0] & 0xff) != opcode) return;
          collected.add(List<int>.from(frame));
          if (!completer.isCompleted && done(frame, collected)) {
            completer.complete();
          }
        });
        try {
          await _write(packet, timeout: timeout);
          await completer.future.timeout(timeout);
          return PacketCollection(
            packets: collected,
            complete: true,
            expectedPackets: expectedCount?.call(collected),
          );
        } on TimeoutException {
          if (collected.isEmpty) {
            throw RingCommandException(
              'RESPONSE_TIMEOUT',
              'opcode 0x${opcode.toRadixString(16)} — no packets',
            );
          }
          debugPrint(
            '[RING][queue] PARTIAL_RESPONSE_TIMEOUT '
            'opcode=0x${opcode.toRadixString(16)} received=${collected.length}',
          );
          return PacketCollection(
            packets: collected,
            complete: false,
            expectedPackets: expectedCount?.call(collected),
          );
        } finally {
          await sub.cancel();
        }
      },
    );
  }

  /// Big-data request/response as ONE transaction. Timeout/cancel resets the
  /// assembler so a half-received fragment never poisons the next frame.
  Future<List<int>> transactBigData(
    List<int> command,
    int tag, {
    Duration timeout = const Duration(seconds: 30),
    bool Function(List<int> frame)? predicate,
    RingCommandPriority? priority,
  }) {
    return _enqueue<List<int>>(
      label: 'bigData(0x${tag.toRadixString(16)})',
      priority: priority,
      body: (epoch) async {
        _bigDataAssembler.reset();
        final completer = Completer<List<int>>();
        final sub = bigDataTagStream(tag).listen((frame) {
          if (predicate != null && !predicate(frame)) return;
          if (!completer.isCompleted) completer.complete(frame);
        });
        try {
          await _writeBigData(command, timeout: timeout);
          return await completer.future.timeout(
            timeout,
            onTimeout: () {
              _bigDataAssembler.reset();
              throw RingCommandException(
                'RESPONSE_TIMEOUT',
                'big-data tag 0x${tag.toRadixString(16)}',
              );
            },
          );
        } finally {
          await sub.cancel();
        }
      },
    );
  }

  /// Fire-and-forget write as a transaction (no response wait). Kept for
  /// realtime streams where responses arrive on [pushStream].
  Future<void> writePacket(
    List<int> packet, {
    RingCommandPriority? priority,
    Duration timeout = const Duration(seconds: 5),
    int retries = 2,
  }) {
    return _enqueue<void>(
      label: 'write(0x${(packet.isEmpty ? 0 : packet[0]).toRadixString(16)})',
      priority: priority,
      body: (epoch) => _write(packet, timeout: timeout, retries: retries),
    );
  }

  Future<void> writeBigDataCommand(
    List<int> data, {
    RingCommandPriority? priority,
    Duration timeout = const Duration(seconds: 5),
  }) {
    return _enqueue<void>(
      label: 'writeBig',
      priority: priority,
      body: (epoch) => _writeBigData(data, timeout: timeout),
    );
  }

  @Deprecated('Use writeBigDataCommand')
  Future<void> writeCommandV2(
    List<int> data, {
    RingCommandPriority? priority,
    Duration timeout = const Duration(seconds: 5),
  }) =>
      writeBigDataCommand(data, priority: priority, timeout: timeout);

  /// Passive wait for a push frame — NOT queued (no write side effect).
  Future<List<int>> waitForOpcode(
    int opcode, {
    Duration timeout = const Duration(seconds: 5),
    bool Function(List<int> packet)? predicate,
  }) {
    startListening();
    late StreamSubscription<List<int>> sub;
    final completer = Completer<List<int>>();

    sub = mainFrames.listen((frame) {
      if ((frame[0] & 0xff) != opcode) return;
      if (predicate != null && !predicate(frame)) return;
      if (!completer.isCompleted) {
        completer.complete(List<int>.from(frame));
        sub.cancel();
      }
    });

    return completer.future.timeout(timeout).whenComplete(() => sub.cancel());
  }

  /// Passive wait for a complete 0xBC frame — NOT queued.
  Future<List<int>> waitForBigData(
    int tag, {
    Duration timeout = const Duration(seconds: 30),
    bool Function(List<int> frame)? predicate,
  }) async {
    startListening();
    final completer = Completer<List<int>>();
    late StreamSubscription<List<int>> sub;
    sub = bigDataTagStream(tag).listen((frame) {
      if (predicate != null && !predicate(frame)) return;
      if (!completer.isCompleted) {
        completer.complete(frame);
        sub.cancel();
      }
    });
    try {
      return await completer.future.timeout(timeout);
    } finally {
      await sub.cancel();
    }
  }

  // ── raw writes (inside a running transaction only) ────────────────────

  Future<void> _write(
    List<int> packet, {
    required Duration timeout,
    int retries = 2,
  }) async {
    var attempt = 0;
    while (true) {
      attempt++;
      try {
        await _transport.writeMainPacket(packet).timeout(
              timeout,
              onTimeout: () =>
                  throw RingCommandException('WRITE_TIMEOUT', 'main write'),
            );
        return;
      } on RingCommandException {
        rethrow;
      } catch (e) {
        debugPrint('[RING] write attempt $attempt failed: $e');
        if (attempt >= retries) {
          throw RingCommandException('WRITE_FAILED', e.toString());
        }
        await Future<void>.delayed(Duration(milliseconds: 300 * attempt));
      }
    }
  }

  Future<void> _writeBigData(
    List<int> data, {
    required Duration timeout,
  }) async {
    try {
      await _transport.writeBigDataCommand(data).timeout(
            timeout,
            onTimeout: () =>
                throw RingCommandException('WRITE_TIMEOUT', 'big-data write'),
          );
    } on RingCommandException {
      rethrow;
    } catch (e) {
      throw RingCommandException('WRITE_FAILED', e.toString());
    }
  }

  bool get isIdle => _pending.isEmpty && _inFlight == null;

  /// Completes when the queue drains (or [timeout] elapses — returns false).
  Future<bool> waitUntilIdle({
    Duration timeout = const Duration(seconds: 30),
  }) async {
    final deadline = DateTime.now().add(timeout);
    while (DateTime.now().isBefore(deadline)) {
      if (isIdle) return true;
      await Future<void>.delayed(const Duration(milliseconds: 50));
    }
    return isIdle;
  }

  @visibleForTesting
  List<String> debugPendingLabels() =>
      UnmodifiableListView(_pending.map((t) => t.label)).toList();
}

class _QueuedTransaction<T> {
  _QueuedTransaction({
    required this.seq,
    required this.label,
    required this.priority,
    required this.epoch,
    required this.body,
  });

  final int seq;
  final String label;
  final RingCommandPriority priority;
  final int epoch;
  final Future<T> Function(int epoch) body;
  final Completer<T> completer = Completer<T>();

  Future<T> run() => body(epoch);

  void complete(T value) {
    if (!completer.isCompleted) completer.complete(value);
  }

  void fail(Object error) {
    if (!completer.isCompleted) completer.completeError(error);
  }
}
