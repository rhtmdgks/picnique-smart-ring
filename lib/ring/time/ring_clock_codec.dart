// Time policy for the Yawell/Colmi ring stack.
//
// The ring keeps a **local wall-clock** calendar: setTime (0x01) sends local
// BCD, and the activity (0x43) / sleep (0xBC/0x27) parsers interpret ring
// dates as local calendar days (same as Gadgetbridge / ring-health-tracker).
// UTC is used only for *storage* timestamps. Mixing the two shifted the KST
// day boundary by 9 hours — this file is the single owner of the policy.

import '../codec/packet_codec.dart';

/// Injectable clock — production uses [SystemClock], tests use a fixed clock.
abstract interface class Clock {
  DateTime now();
}

/// Real wall clock (local timezone).
class SystemClock implements Clock {
  const SystemClock();

  @override
  DateTime now() => DateTime.now();
}

/// Fixed clock for tests.
class FixedClock implements Clock {
  FixedClock(this._value);

  DateTime _value;

  set value(DateTime v) => _value = v;

  @override
  DateTime now() => _value;
}

abstract final class RingClockCodec {
  /// Local calendar day key `yyyyMMdd` (e.g. 2026-07-11 → 20260711).
  static int localDayKey(DateTime local) {
    final l = local.isUtc ? local.toLocal() : local;
    return l.year * 10000 + l.month * 100 + l.day;
  }

  /// Local midnight of [value]'s calendar day.
  static DateTime localDayStart(DateTime value) {
    final l = value.isUtc ? value.toLocal() : value;
    return DateTime(l.year, l.month, l.day);
  }

  /// Parse a `yyyyMMdd` key back to local midnight.
  static DateTime dayStartFromKey(int dayKey) =>
      DateTime(dayKey ~/ 10000, (dayKey ~/ 100) % 100, dayKey % 100);

  /// BCD wall-clock payload for the 0x01 setTime command — **local** fields.
  /// KST 2026-07-11 00:01:02 → [0x26, 0x07, 0x11, 0x00, 0x01, 0x02].
  static List<int> encodeBcdLocalClock(DateTime local) {
    final l = local.isUtc ? local.toLocal() : local;
    assert(l.year >= 2000 && l.year < 2100);
    return [
      PacketCodec.byteToBcd(l.year % 100),
      PacketCodec.byteToBcd(l.month),
      PacketCodec.byteToBcd(l.day),
      PacketCodec.byteToBcd(l.hour),
      PacketCodec.byteToBcd(l.minute),
      PacketCodec.byteToBcd(l.second),
    ];
  }

  /// Wall-clock "epoch" the ring expects for history requests (0x15 …):
  /// the local Y/M/D-h/m/s components stuffed into a UTC constructor.
  /// This is NOT a Unix UTC epoch — it deliberately ignores the zone offset
  /// so the numeric day boundary matches the ring's local calendar.
  static int encodeLocalWallClockEpoch(DateTime local) {
    final l = local.isUtc ? local.toLocal() : local;
    return DateTime.utc(l.year, l.month, l.day, l.hour, l.minute, l.second)
            .millisecondsSinceEpoch ~/
        1000;
  }

  /// Wall-clock epoch of local midnight of [local]'s calendar day.
  static int encodeLocalMidnightWallClockEpoch(DateTime local) {
    final l = local.isUtc ? local.toLocal() : local;
    return DateTime.utc(l.year, l.month, l.day).millisecondsSinceEpoch ~/ 1000;
  }

  /// UTC storage timestamp for a local measurement instant.
  static DateTime toStorageUtc(DateTime local) => local.toUtc();

  /// Local display time for a stored UTC timestamp.
  static DateTime toDisplayLocal(DateTime storedUtc) => storedUtc.toLocal();

  /// Structured one-line log payload for time-sync verification
  /// (`[RING_CLOCK] local=… utc=… offsetMin=… dayKey=… setTimeBytes=…`).
  static String describeSync(DateTime local) {
    final l = local.isUtc ? local.toLocal() : local;
    final bytes = encodeBcdLocalClock(l)
        .map((b) => '0x${b.toRadixString(16).padLeft(2, '0')}')
        .join(',');
    return '[RING_CLOCK] local=${l.toIso8601String()} '
        'utc=${l.toUtc().toIso8601String()} '
        'offsetMin=${l.timeZoneOffset.inMinutes} '
        'dayKey=${localDayKey(l)} '
        'setTimeBytes=[$bytes]';
  }
}
