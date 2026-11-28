// §5.3 BLE transaction queue tests — fake transport, no flutter_blue_plus.

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:picnique_rosary_healthcare_smartring/ring/codec/packet_codec.dart';
import 'package:picnique_rosary_healthcare_smartring/ring/transport/ring_command_queue.dart';
import 'package:picnique_rosary_healthcare_smartring/ring/transport/ring_transport.dart';

class FakeRingTransport implements RingLinkTransport {
  final mainController = StreamController<List<int>>.broadcast();
  final bigDataController = StreamController<List<int>>.broadcast();

  @override
  bool isConnected = true;

  /// Written packets, in order. Set [onWrite] to auto-respond.
  final List<List<int>> written = [];
  final List<List<int>> writtenBigData = [];

  void Function(List<int> packet)? onWrite;
  void Function(List<int> data)? onBigDataWrite;
  Future<void> Function()? writeDelay;
  bool failWrites = false;

  int recoverCalls = 0;
  bool recoverResult = true;

  @override
  Stream<List<int>> get notifyMain => mainController.stream;

  @override
  Stream<List<int>> get notifyBigData => bigDataController.stream;

  @override
  Future<void> writeMainPacket(List<int> packet) async {
    if (failWrites) throw StateError('write failed');
    final delay = writeDelay;
    if (delay != null) await delay();
    written.add(List<int>.from(packet));
    onWrite?.call(packet);
  }

  @override
  Future<void> writeBigDataCommand(List<int> data) async {
    if (failWrites) throw StateError('big write failed');
    writtenBigData.add(List<int>.from(data));
    onBigDataWrite?.call(data);
  }

  @override
  Future<bool> recoverGattSession() async {
    recoverCalls++;
    return recoverResult;
  }

  /// Emit a valid 16-byte main frame for [opcode].
  void emit(int opcode, [List<int>? subData]) {
    mainController.add(PacketCodec.makePacket(opcode, subData));
  }

  Future<void> dispose() async {
    await mainController.close();
    await bigDataController.close();
  }
}

void main() {
  late FakeRingTransport transport;
  late RingCommandQueue queue;

  setUp(() {
    transport = FakeRingTransport();
    queue = RingCommandQueue(transport);
    queue.startListening();
  });

  tearDown(() async {
    await queue.stopListening();
    await transport.dispose();
  });

  List<int> packetFor(int opcode, [List<int>? sub]) =>
      PacketCodec.makePacket(opcode, sub);

  group('response isolation', () {
    test('two same-opcode transactions do not share one response', () async {
      // Respond with a distinct payload per write, echoing a counter byte.
      var writeCount = 0;
      transport.onWrite = (p) {
        writeCount++;
        final marker = writeCount;
        scheduleMicrotask(() => transport.emit(0x03, [marker]));
      };

      final a = queue.transact(0x03, packetFor(0x03, [1]));
      final b = queue.transact(0x03, packetFor(0x03, [2]));
      final ra = await a;
      final rb = await b;

      // Serialized: first transaction consumed marker 1, second marker 2 —
      // the old write-only queue completed both with the first frame.
      expect(ra[1], 1);
      expect(rb[1], 2);
      expect(transport.written.length, 2);
    });

    test('stale cached response is not consumed by default', () async {
      // Prime the opcode cache with an unsolicited frame.
      transport.emit(0x03, [99]);
      await Future<void>.delayed(Duration.zero);

      transport.onWrite = (p) {
        scheduleMicrotask(() => transport.emit(0x03, [7]));
      };
      final rsp = await queue.transact(0x03, packetFor(0x03));
      expect(rsp[1], 7, reason: 'must wait for fresh frame, not cache');
    });
  });

  group('priority ordering', () {
    test('manual pending runs before backgroundSync pending', () async {
      final order = <int>[];
      final gate = Completer<void>();
      transport.writeDelay = () => gate.future;
      transport.onWrite = (p) => order.add(p[1]);

      // Occupy the queue with the first write, then enqueue bg before manual.
      final first = queue.writePacket(
        packetFor(0x10, [0]),
        priority: RingCommandPriority.connection,
      );
      final bg = queue.writePacket(
        packetFor(0x10, [3]),
        priority: RingCommandPriority.backgroundSync,
      );
      final manual = queue.writePacket(
        packetFor(0x10, [1]),
        priority: RingCommandPriority.manual,
      );
      transport.writeDelay = null;
      gate.complete();
      await Future.wait([first, bg, manual]);

      expect(order, [0, 1, 3]);
    });

    test('same priority keeps FIFO', () async {
      final order = <int>[];
      final gate = Completer<void>();
      transport.writeDelay = () => gate.future;
      transport.onWrite = (p) => order.add(p[1]);

      final first = queue.writePacket(packetFor(0x10, [0]));
      final futures = [
        for (var i = 1; i <= 3; i++)
          queue.writePacket(
            packetFor(0x10, [i]),
            priority: RingCommandPriority.backgroundSync,
          ),
      ];
      transport.writeDelay = null;
      gate.complete();
      await Future.wait([first, ...futures]);

      expect(order, [0, 1, 2, 3]);
    });

    test('zone-provided priority is used when none passed', () async {
      final order = <int>[];
      final gate = Completer<void>();
      transport.writeDelay = () => gate.future;
      transport.onWrite = (p) => order.add(p[1]);

      final first = queue.writePacket(packetFor(0x10, [0]));
      final bg = queue.writePacket(
        packetFor(0x10, [2]),
        priority: RingCommandPriority.backgroundSync,
      );
      final manual = runZoned(
        () => queue.writePacket(packetFor(0x10, [1])),
        zoneValues: {ringCommandPriorityZoneKey: RingCommandPriority.manual},
      );
      transport.writeDelay = null;
      gate.complete();
      await Future.wait([first, bg, manual]);

      expect(order, [0, 1, 2]);
    });
  });

  group('timeouts and recovery', () {
    test('write failure surfaces WRITE_FAILED and next command still runs',
        () async {
      transport.failWrites = true;
      await expectLater(
        queue.writePacket(packetFor(0x10), retries: 1),
        throwsA(isA<RingCommandException>()
            .having((e) => e.code, 'code', 'WRITE_FAILED')),
      );

      transport.failWrites = false;
      transport.onWrite = (p) {
        scheduleMicrotask(() => transport.emit(0x03, [5]));
      };
      final rsp = await queue.transact(0x03, packetFor(0x03));
      expect(rsp[1], 5);
    });

    test('response timeout throws RESPONSE_TIMEOUT, next command recovers',
        () async {
      await expectLater(
        queue.transact(
          0x03,
          packetFor(0x03),
          timeout: const Duration(milliseconds: 50),
        ),
        throwsA(isA<RingCommandException>()
            .having((e) => e.code, 'code', 'RESPONSE_TIMEOUT')),
      );

      transport.onWrite = (p) {
        scheduleMicrotask(() => transport.emit(0x03, [8]));
      };
      final rsp = await queue.transact(0x03, packetFor(0x03));
      expect(rsp[1], 8);
      expect(queue.consecutiveTimeouts, 0, reason: 'success resets counter');
    });

    test('partial multi-packet response returns complete=false', () async {
      transport.onWrite = (p) {
        // Send 1 of an advertised 3-packet burst, then stall.
        scheduleMicrotask(
          () => transport.emit(0x43, [0x26, 0x07, 0x11, 4, 0, 3]),
        );
      };
      final result = await queue.transactCollect(
        0x43,
        packetFor(0x43),
        timeout: const Duration(milliseconds: 80),
        done: (p, all) => (p[5] & 0xff) == (p[6] & 0xff) - 1,
      );
      expect(result.complete, isFalse);
      expect(result.receivedPackets, 1);
    });

    test('multi-packet timeout with zero packets throws RESPONSE_TIMEOUT',
        () async {
      await expectLater(
        queue.transactCollect(
          0x43,
          packetFor(0x43),
          timeout: const Duration(milliseconds: 50),
          done: (p, all) => false,
        ),
        throwsA(isA<RingCommandException>()
            .having((e) => e.code, 'code', 'RESPONSE_TIMEOUT')),
      );
    });

    test(
        'big-data timeout resets assembler; next complete frame parses fine',
        () async {
      // First transaction: dangle a fragmented frame (header only).
      transport.onBigDataWrite = (d) {
        // 0xBC frame header claiming 10-byte payload, but only 4 bytes sent.
        transport.bigDataController.add([0xbc, 0x27, 10, 0]);
      };
      await expectLater(
        queue.transactBigData(
          [0xbc, 0x27],
          0x27,
          timeout: const Duration(milliseconds: 80),
        ),
        throwsA(isA<RingCommandException>()
            .having((e) => e.code, 'code', 'RESPONSE_TIMEOUT')),
      );

      // Second transaction: a complete frame must parse in isolation.
      transport.onBigDataWrite = (d) {
        // [0xbc, tag, lenLE(2), payload(len), crc16(2)] — total len + 6.
        transport.bigDataController.add([0xbc, 0x27, 2, 0, 0xaa, 0xbb, 0, 0]);
      };
      final frame = await queue.transactBigData(
        [0xbc, 0x27],
        0x27,
        timeout: const Duration(milliseconds: 300),
      );
      expect(frame[0], 0xbc);
      expect(frame[1], 0x27);
      expect(frame.sublist(4, 6), [0xaa, 0xbb]);
    });

    test('recovery escalation: soft recover at 2, reconnect callback at 3',
        () async {
      var reconnectRequests = 0;
      queue.onReconnectNeeded = () => reconnectRequests++;

      Future<void> timeoutOnce() async {
        try {
          await queue.transact(
            0x03,
            packetFor(0x03),
            timeout: const Duration(milliseconds: 30),
          );
        } on RingCommandException {
          // expected
        }
        // let _handleTimeout finish inside the drain loop
        await queue.waitUntilIdle(timeout: const Duration(seconds: 1));
      }

      await timeoutOnce();
      expect(transport.recoverCalls, 0);
      await timeoutOnce();
      expect(transport.recoverCalls, 1, reason: 'stage-2 soft GATT recovery');
      expect(reconnectRequests, 0);
      await timeoutOnce();
      expect(reconnectRequests, 1, reason: 'stage-3 reconnect exactly once');
      expect(queue.consecutiveTimeouts, 0);
    });
  });

  group('close semantics', () {
    test('stopListening fails pending and in-flight with QUEUE_CLOSED',
        () async {
      final gate = Completer<void>();
      transport.writeDelay = () => gate.future;

      final inFlight = queue.writePacket(packetFor(0x10, [0]));
      final pending = queue.transact(0x03, packetFor(0x03));

      final inFlightErr = expectLater(
        inFlight,
        throwsA(isA<RingCommandException>()
            .having((e) => e.code, 'code', 'QUEUE_CLOSED')),
      );
      final pendingErr = expectLater(
        pending,
        throwsA(isA<RingCommandException>()
            .having((e) => e.code, 'code', 'QUEUE_CLOSED')),
      );

      await queue.stopListening();
      gate.complete();
      await Future.wait([inFlightErr, pendingErr]);
    });

    test('transaction queued before stopListening fails, epoch advances',
        () async {
      final epochBefore = queue.sessionEpoch;
      await queue.stopListening();
      expect(queue.sessionEpoch, epochBefore + 1);

      // New-session transaction works after startListening again.
      queue.startListening();
      transport.onWrite = (p) {
        scheduleMicrotask(() => transport.emit(0x03, [1]));
      };
      final rsp = await queue.transact(0x03, packetFor(0x03));
      expect(rsp[1], 1);
    });

    test('frames from an older session epoch never satisfy new transactions',
        () async {
      // Prime cache in epoch N.
      transport.emit(0x03, [42]);
      await Future<void>.delayed(Duration.zero);

      await queue.stopListening(); // epoch N+1
      queue.startListening();

      // allowCached=true would be the only consumer of the cache — but the
      // cache was cleared and epoch-tagged, so a fresh response is required.
      transport.onWrite = (p) {
        scheduleMicrotask(() => transport.emit(0x03, [7]));
      };
      final rsp = await queue.transact(
        0x03,
        packetFor(0x03),
        allowCached: true,
      );
      expect(rsp[1], 7);
    });
  });
}
