// Source: colmi-docs Pressure ID 55 / 0x37 (community reverse-engineering)
// Native: Android BleBridge.syncPressure / iOS getSchedualStressData

import 'package:flutter/foundation.dart';

import '../codec/packet_codec.dart';
import '../ring_protocol_constants.dart';
import '../time/ring_clock_codec.dart';
import '../transport/ring_command_queue.dart';

class StressHistorySample {
  const StressHistorySample({required this.value, required this.timestamp});
  final int value;
  final DateTime timestamp;
}

class StressHistoryLog {
  StressHistoryLog({
    required this.samples,
    required this.dayStart,
    required this.intervalMinutes,
    required this.daysAgo,
  });

  final List<StressHistorySample> samples;
  final DateTime dayStart;
  final int intervalMinutes;
  final int daysAgo;
}

/// Firmware stress history via opcode 0x37 (Pressure / scheduled stress).
class StressHistoryCommand {
  StressHistoryCommand(this._queue, {Clock clock = const SystemClock()})
      : _clock = clock;

  final RingCommandQueue _queue;
  final Clock _clock;

  /// Fetch one local calendar day by [daysAgo] (0=today … 6).
  Future<StressHistoryLog?> fetchDaysAgo(int daysAgo) async {
    final offset = daysAgo.clamp(0, 6);
    final now = _clock.now();
    final dayStart = RingClockCodec.localDayStart(now)
        .subtract(Duration(days: offset));
    final packet = PacketCodec.makePacket(
      RingProtocolConstants.cmdSyncStress,
      [offset],
    );
    final collection = await _queue.transactCollect(
      RingProtocolConstants.cmdSyncStress,
      packet,
      timeout: const Duration(seconds: 15),
      done: (p, all) => isStressComplete(p, all),
    );
    if (!collection.complete) {
      debugPrint(
        '[RING][stress] partial 0x37 daysAgo=$offset '
        'packets=${collection.receivedPackets}',
      );
    }
    return parsePackets(
      collection.packets,
      dayStart: dayStart,
      daysAgo: offset,
      now: now,
    );
  }

  /// Visible for unit tests — packet assembly without BLE.
  @visibleForTesting
  static bool isStressComplete(List<int> packet, List<List<int>> all) {
    if (packet.length < 2) return false;
    final sub = packet[1] & 0xff;
    if (sub == 0xff) return true;
    if (sub == 0) return false;
    if (all.isEmpty) return false;
    final header = all.firstWhere((p) => (p[1] & 0xff) == 0, orElse: () => []);
    if (header.length < 3) return false;
    final size = header[2] & 0xff;
    if (size <= 0) return sub >= 1;
    return sub == size - 1;
  }

  /// Visible for unit tests.
  @visibleForTesting
  static StressHistoryLog? parsePackets(
    List<List<int>> packets, {
    required DateTime dayStart,
    required int daysAgo,
    DateTime? now,
  }) {
    if (packets.isEmpty) return null;
    if (packets.any((p) => p.length > 1 && (p[1] & 0xff) == 0xff)) {
      return null;
    }

    final header = packets.firstWhere(
      (p) => p.length > 1 && (p[1] & 0xff) == 0,
      orElse: () => [],
    );
    if (header.length < 4) return null;

    final range = header[3] & 0xff;
    final interval = range > 0 ? range : 30;
    // 24h / interval — native defaults to 30 → 48 slots.
    final slotCount = (24 * 60) ~/ interval;
    final raw = List<int>.filled(slotCount, 0);

    for (final packet in packets) {
      if (packet.length < 4) continue;
      final sub = packet[1] & 0xff;
      if (sub == 0) continue;
      final startOffset = packet[2] & 0xff;
      // index 1 and >1: byte[2]=offset, then up to 12 stress bytes.
      final dataEnd = packet.length > 15 ? 15 : packet.length - 1;
      var idx = startOffset;
      for (var i = 3; i < dataEnd && idx < raw.length; i++, idx++) {
        raw[idx] = packet[i] & 0xff;
      }
    }

    final clockNow = now ?? DateTime.now();
    if (_isSameDay(dayStart, clockNow)) {
      final slots = (clockNow.hour * 60 + clockNow.minute) ~/ interval;
      for (var i = slots; i < raw.length; i++) {
        raw[i] = 0;
      }
    }

    final samples = <StressHistorySample>[];
    for (var i = 0; i < raw.length; i++) {
      final v = raw[i];
      if (v <= 0) continue;
      samples.add(
        StressHistorySample(
          value: v,
          timestamp: dayStart.add(Duration(minutes: i * interval)),
        ),
      );
    }

    return StressHistoryLog(
      samples: samples,
      dayStart: dayStart,
      intervalMinutes: interval,
      daysAgo: daysAgo,
    );
  }

  static bool _isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;
}
