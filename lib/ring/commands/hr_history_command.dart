// Source: colmi_r02_client/colmi_r02_client/hr.py HeartRateLogParser (MIT)
// Source: Gadgetbridge YawellRingDeviceSupport HR sync (AGPL-3.0)

import 'package:flutter/foundation.dart';

import '../codec/packet_codec.dart';
import '../ring_protocol_constants.dart';
import '../time/ring_clock_codec.dart';
import '../transport/ring_command_queue.dart';

class HeartRateSample {
  const HeartRateSample({required this.bpm, required this.timestamp});
  final int bpm;
  final DateTime timestamp;
}

class HeartRateLog {
  HeartRateLog({
    required this.samples,
    required this.dayStart,
    required this.intervalMinutes,
  });

  final List<HeartRateSample> samples;
  final DateTime dayStart;
  final int intervalMinutes;
}

class NoHeartRateData {
  const NoHeartRateData();
}

sealed class HeartRateLogResult {}

class HeartRateLogData extends HeartRateLogResult {
  HeartRateLogData(this.log);
  final HeartRateLog log;
}

class HeartRateNoData extends HeartRateLogResult {
  HeartRateNoData();
}

class HrHistoryCommand {
  HrHistoryCommand(this._queue, {Clock clock = const SystemClock()})
      : _clock = clock;

  final RingCommandQueue _queue;
  final Clock _clock;

  /// Fetch HR log for [localDay] — a **local** calendar day.
  ///
  /// The 0x15 request epoch is the ring's wall-clock epoch (local Y/M/D in a
  /// UTC constructor, see [RingClockCodec.encodeLocalWallClockEpoch]); sample
  /// timestamps are anchored to the same local midnight so request and result
  /// share one day policy.
  Future<HeartRateLogResult> fetchDay(DateTime localDay) async {
    final dayStart = RingClockCodec.localDayStart(localDay);
    final epochSec = RingClockCodec.encodeLocalMidnightWallClockEpoch(dayStart);
    debugPrint(
      '[RING_CLOCK] 0x15 request localDay=${RingClockCodec.localDayKey(dayStart)} '
      'wallEpoch=$epochSec',
    );
    final subData = PacketCodec.packUint32Le(epochSec);
    final packet = PacketCodec.makePacket(
      RingProtocolConstants.cmdSyncHeartRate,
      subData,
    );
    final collection = await _queue.transactCollect(
      RingProtocolConstants.cmdSyncHeartRate,
      packet,
      timeout: const Duration(seconds: 15),
      done: (p, all) => _isHrComplete(p, all),
    );
    if (!collection.complete) {
      // HR rows upsert per-slot (no day replace), so partial data is usable —
      // but log it so a stuck sync is visible.
      debugPrint(
        '[RING][hr] partial 0x15 day=${RingClockCodec.localDayKey(dayStart)} '
        'packets=${collection.receivedPackets}',
      );
    }
    return _parse(collection.packets, dayStart);
  }

  Future<HeartRateLog?> fetchDayLog(DateTime day) async {
    final result = await fetchDay(day);
    return switch (result) {
      HeartRateLogData(:final log) => log,
      HeartRateNoData() => null,
    };
  }

  bool _isHrComplete(List<int> packet, List<List<int>> all) {
    final sub = packet[1] & 0xff;
    if (sub == 0xff) return true;
    if (sub == 0) return false;
    if (all.isEmpty) return false;
    final header = all.firstWhere((p) => (p[1] & 0xff) == 0, orElse: () => []);
    if (header.isEmpty) return false;
    final size = header[2] & 0xff;
    return sub == size - 1;
  }

  HeartRateLogResult _parse(
    List<List<int>> packets,
    DateTime dayStart,
  ) {
    if (packets.isEmpty) return HeartRateNoData();
    if (packets.any((p) => (p[1] & 0xff) == 0xff)) {
      return HeartRateNoData();
    }

    final header = packets.firstWhere(
      (p) => (p[1] & 0xff) == 0,
      orElse: () => [],
    );
    if (header.isEmpty) return HeartRateNoData();

    final size = header[2] & 0xff;
    final range = header[3] & 0xff;
    final interval = range > 0 ? range : 5;

    final raw = List<int>.filled(size * 13, -1);
    var index = 0;

    for (final packet in packets) {
      final sub = packet[1] & 0xff;
      if (sub == 0) continue;
      if (sub == 1) {
        for (var i = 6; i < 15; i++) {
          if (index < raw.length) raw[index++] = packet[i] & 0xff;
        }
      } else {
        for (var i = 2; i < 15; i++) {
          if (index < raw.length) raw[index++] = packet[i] & 0xff;
        }
      }
    }

    var hr = raw.length > 288 ? raw.sublist(0, 288) : List<int>.from(raw);
    while (hr.length < 288) {
      hr.add(0);
    }

    final now = _clock.now();
    if (_isSameDay(dayStart, now)) {
      final slots = (now.hour * 60 + now.minute) ~/ interval;
      for (var i = slots; i < hr.length; i++) {
        hr[i] = 0;
      }
    }

    final samples = <HeartRateSample>[];
    for (var i = 0; i < hr.length; i++) {
      final bpm = hr[i];
      if (bpm > 0) {
        samples.add(
          HeartRateSample(
            bpm: bpm,
            timestamp: dayStart.add(Duration(minutes: i * interval)),
          ),
        );
      }
    }

    return HeartRateLogData(
      HeartRateLog(
        samples: samples,
        dayStart: dayStart,
        intervalMinutes: interval,
      ),
    );
  }

  bool _isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;
}
