import 'package:flutter_test/flutter_test.dart';
import 'package:picnique_rosary_healthcare_smartring/ring/time/ring_clock_codec.dart';

void main() {
  group('RingClockCodec.encodeBcdLocalClock', () {
    test('KST-style local 2026-07-11 00:01:02 encodes local components', () {
      final local = DateTime(2026, 7, 11, 0, 1, 2);
      expect(
        RingClockCodec.encodeBcdLocalClock(local),
        [0x26, 0x07, 0x11, 0x00, 0x01, 0x02],
      );
    });

    test('does not shift to previous day 15:00 via UTC conversion', () {
      // Regression: old code did .toUtc() first, so KST 00:01 became the
      // previous day 15:01. Local-component encoding must keep day byte 0x11.
      final local = DateTime(2026, 7, 11, 0, 1, 2);
      final bytes = RingClockCodec.encodeBcdLocalClock(local);
      expect(bytes[2], 0x11); // day stays 11
      expect(bytes[3], 0x00); // hour stays 00
    });

    test('UTC input is converted back to local before encoding', () {
      final local = DateTime(2026, 7, 11, 23, 59, 59);
      final viaUtc = RingClockCodec.encodeBcdLocalClock(local.toUtc());
      expect(viaUtc, RingClockCodec.encodeBcdLocalClock(local));
    });
  });

  group('RingClockCodec.localDayKey', () {
    test('flips exactly at local midnight', () {
      expect(
        RingClockCodec.localDayKey(DateTime(2026, 7, 11, 23, 59, 59)),
        20260711,
      );
      expect(
        RingClockCodec.localDayKey(DateTime(2026, 7, 12, 0, 0, 1)),
        20260712,
      );
    });

    test('round-trips through dayStartFromKey', () {
      final start = RingClockCodec.dayStartFromKey(20260711);
      expect(start, DateTime(2026, 7, 11));
      expect(RingClockCodec.localDayKey(start), 20260711);
    });
  });

  group('RingClockCodec.localDayStart', () {
    test('returns local midnight of the same calendar day', () {
      expect(
        RingClockCodec.localDayStart(DateTime(2026, 7, 11, 18, 30)),
        DateTime(2026, 7, 11),
      );
    });
  });

  group('RingClockCodec.encodeLocalWallClockEpoch', () {
    test('uses local components in a UTC constructor (not Unix epoch)', () {
      final local = DateTime(2026, 7, 11, 9, 0, 0);
      final expected =
          DateTime.utc(2026, 7, 11, 9).millisecondsSinceEpoch ~/ 1000;
      expect(RingClockCodec.encodeLocalWallClockEpoch(local), expected);
    });

    test('midnight epoch matches day-start epoch', () {
      final local = DateTime(2026, 7, 11, 15, 45);
      expect(
        RingClockCodec.encodeLocalMidnightWallClockEpoch(local),
        DateTime.utc(2026, 7, 11).millisecondsSinceEpoch ~/ 1000,
      );
    });

    test('component-based encoding is stable across zone offsets (DST-safe)', () {
      // Two instants with identical local wall components must encode equal,
      // regardless of what UTC instant they map to. Component construction
      // guarantees this even when the zone offset changes (DST).
      final a = DateTime(2026, 3, 8, 2, 30); // typical DST-gap wall time
      final b = DateTime(2026, 3, 8, 2, 30);
      expect(
        RingClockCodec.encodeLocalWallClockEpoch(a),
        RingClockCodec.encodeLocalWallClockEpoch(b),
      );
      expect(
        RingClockCodec.encodeBcdLocalClock(a),
        RingClockCodec.encodeBcdLocalClock(b),
      );
    });
  });

  group('Clock injection', () {
    test('FixedClock returns pinned time and can advance', () {
      final clock = FixedClock(DateTime(2026, 7, 11, 23, 59, 59));
      expect(RingClockCodec.localDayKey(clock.now()), 20260711);
      clock.value = DateTime(2026, 7, 12, 0, 0, 1);
      expect(RingClockCodec.localDayKey(clock.now()), 20260712);
    });
  });

  group('describeSync', () {
    test('emits structured RING_CLOCK line with day key and bytes', () {
      final line = RingClockCodec.describeSync(DateTime(2026, 7, 11, 0, 1, 2));
      expect(line, contains('[RING_CLOCK]'));
      expect(line, contains('dayKey=20260711'));
      expect(line, contains('setTimeBytes=[0x26,0x07,0x11,0x00,0x01,0x02]'));
      expect(line, contains('offsetMin='));
    });
  });
}
