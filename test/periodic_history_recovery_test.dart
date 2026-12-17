import 'package:flutter_test/flutter_test.dart';
import 'package:picnique_rosary_healthcare_smartring/integrations/rwfit/periodic_history_recovery.dart';
import 'package:rwfit_ble/rwfit_ble.dart';

void main() {
  test('257 slots across fragmented saves are evaluated without eviction', () {
    final r = PeriodicHistoryRecovery();
    final at = DateTime.utc(2026, 1, 1);
    DateTime slot(int index) => at.add(Duration(hours: index));
    r.configure('bo', const TimedConfig(isOpen: true));
    r.saved('bo', [slot(-2), slot(-1)]);
    r.reconnect(at, slot(257));
    for (var i = 0; i < 257; i += 16) {
      if (i == 256) r.saved('bo', [slot(300), slot(301)]);
      r.saved('bo', [for (var j = i; j < i + 16 && j < 257; j++) slot(j)]);
    }
    expect(r.pending, isNot(contains('bo')));
  });
  test(
    'changes to cadence or OFF preserve confirmed past gaps until saved',
    () {
      final r = PeriodicHistoryRecovery();
      final at = DateTime.utc(2026, 1, 1);
      DateTime slot(int index) => at.add(Duration(minutes: index * 30));
      r.configure('hr', const TimedConfig(isOpen: true, duration: 30));
      r.saved('hr', [slot(-2), slot(-1)]);
      r.reconnect(at, slot(4));
      r.configure('hr', const TimedConfig(isOpen: true, duration: 60));
      r.saved('hr', [slot(0), slot(2)]);
      expect(r.known, contains('hr'));
      r.configure('hr', const TimedConfig(isOpen: false));
      expect(r.known, contains('hr'));
      r.saved('hr', [slot(1), slot(3)]);
      expect(r.pending, isNot(contains('hr')));
    },
  );

  final start = DateTime.utc(2026, 1, 8, 12, 12);
  DateTime hour(int h) => DateTime.utc(2026, 1, 8, h);
  const hourly = TimedConfig(isOpen: true);
  late PeriodicHistoryRecovery recovery;
  test('a cold reconnect keeps only hints until an explicit settings read', () {
    final cold = PeriodicHistoryRecovery();
    cold.reconnect(start, hour(15));
    expect(cold.known, isEmpty);
    expect(cold.hasConfiguredWindow, isFalse);
    cold.configure('bo', const TimedConfig(isOpen: false));
    cold.saved('pressure', [hour(11), hour(12)]);
    cold.configure('pressure', hourly);
    expect(cold.known, {'pressure'});
    expect(cold.unverified, {'hr'});
    expect(cold.hasConfiguredWindow, isTrue);
  });
  setUp(() {
    recovery = PeriodicHistoryRecovery();
    recovery.configure('hr', const TimedConfig(isOpen: true, duration: 30));
    recovery.configure('bo', hourly);
    recovery.configure('pressure', hourly);
  });

  test(
    'unverified intervals stay independent until durable timestamps cover them',
    () {
      recovery.reconnect(start, hour(15));
      expect(recovery.unverified, {'hr', 'bo', 'pressure'});
      expect(recovery.known, isEmpty);
      recovery.saved('hr', [
        hour(12).add(const Duration(minutes: 30)),
        hour(13),
        hour(13).add(const Duration(minutes: 30)),
        hour(14),
        hour(14).add(const Duration(minutes: 30)),
      ]);
      recovery.saved('bo', [hour(15)]);
      recovery.saved('pressure', [hour(15)]);
      expect(recovery.unverified, {'bo', 'pressure'});
      recovery.saved('bo', [hour(13), hour(14)]);
      expect(recovery.unverified, {'pressure'});
      recovery.saved('bo', [hour(13), hour(14)]);
      expect(recovery.unverified, {'pressure'});
      recovery.saved('pressure', [hour(11), hour(12), hour(13)]);
      expect(recovery.known, {'pressure'});
      recovery.saved('pressure', [hour(14)]);
      expect(recovery.pending, isEmpty);
    },
  );

  test('separate drops never imply missing slots between outages', () {
    recovery.saved('bo', [hour(11), hour(12)]);
    recovery.reconnect(start, hour(14));
    recovery.reconnect(hour(16), hour(17));
    expect(recovery.known, {'bo'});
    recovery.saved('bo', [hour(16)]);
    expect(recovery.known, {'bo'});
    recovery.saved('bo', [hour(13)]);
    expect(recovery.known, isEmpty);
  });

  test('settings changes and disabled metrics discard outdated evidence', () {
    recovery.reconnect(start, hour(15));
    recovery.configure('bo', const TimedConfig(isOpen: false));
    recovery.configure('hr', hourly);
    recovery.configure('pressure', hourly);
    expect(recovery.pending, {'pressure'});
    recovery.clear();
    expect(recovery.pending, isEmpty);
  });

  test('connection flapping retains more than 32 distinct gaps on restart', () {
    final first = hour(10);
    final end = first.add(const Duration(seconds: 30));
    for (var i = 0; i < 46; i++) {
      final shift = Duration(minutes: i * 2);
      recovery.reconnect(first.add(shift), end.add(shift));
      recovery.reconnect(first.add(shift), end.add(shift)); // duplicate
    }
    final saved = recovery.snapshot();
    expect(saved, hasLength(46 * 3));
    final restarted = PeriodicHistoryRecovery()..restore(saved);
    expect(restarted.snapshot(), saved);
  });

  test('a partial-day schedule or inconsistent cadence never proves a gap', () {
    recovery.configure('hr', const TimedConfig(isOpen: true, startHour: 9));
    recovery.saved('hr', [hour(11), hour(12)]);
    recovery.saved('bo', [hour(9), hour(12)]);
    recovery.reconnect(start, hour(15));
    expect(recovery.known, isEmpty);
    expect(recovery.unverified, containsAll(['bo', 'hr']));
  });
}
