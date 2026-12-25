import 'package:rwfit_ble/rwfit_ble.dart';

import 'periodic_sample_coverage.dart';

class _Window {
  _Window(this.start, this.end, this.schedule);
  TimedConfig? schedule;
  final DateTime start;
  final DateTime end;
  DateTime? firstSlot;
}

/// Measurement-time evidence for one binding. A successful history transfer by
/// itself cannot close an interval. Only call saved() after a committed save.
class PeriodicHistoryRecovery {
  final _settings = <String, TimedConfig>{};
  final _times = <String, Set<DateTime>>{};
  final _windows = <String, List<_Window>>{};

  // A failed transfer is a reason to check unanswered metrics. There is
  // no timestamp evidence for an outage or an expected slot in that case.
  final _unanswered = <String>{};

  void interrupted(Set<String> committed) {
    if (pending.isNotEmpty) return;
    for (final entry in _settings.entries) {
      if (entry.value.isOpen && !committed.contains(entry.key)) {
        _unanswered.add(entry.key);
      }
    }
  }

  void answered(String kind) => _unanswered.remove(kind);

  Set<String> get known => {
    for (final e in _windows.entries)
      if (e.value.any((w) => w.firstSlot != null)) e.key,
  };
  Set<String> get unverified => {
    for (final e in _windows.entries)
      if (e.value.any((w) => w.firstSlot == null)) e.key,
  };
  Set<String> get pending => {..._windows.keys, ..._unanswered};
  Set<String> get missingSettings => {
    for (final entry in _windows.entries)
      if (!_settings.containsKey(entry.key) &&
          entry.value.any((window) => window.schedule == null))
        entry.key,
  };
  bool get hasConfiguredWindow =>
      _unanswered.isNotEmpty ||
      _windows.values.any(
        (windows) => windows.any((window) => window.schedule != null),
      );

  // This checkpoint contains only unresolved windows, never measurement values.
  List<Map<String, Object?>> snapshot() => [
    for (final kind in _unanswered) {'kind': kind, 'unanswered': true},
    for (final entry in _windows.entries)
      for (final w in entry.value)
        {
          'kind': entry.key,
          'start': w.start.microsecondsSinceEpoch,
          'end': w.end.microsecondsSinceEpoch,
          'slot': w.firstSlot?.microsecondsSinceEpoch,
          'schedule': w.schedule?.toMap(),
        },
  ];

  void restore(List<dynamic> rows) {
    for (final row in rows.whereType<Map>()) {
      final kind = row['kind'];
      if (!const {'hr', 'bo', 'pressure'}.contains(kind)) continue;
      if (row['unanswered'] == true) {
        _unanswered.add(kind as String);
        continue;
      }
      final raw = row['schedule'];
      final schedule = raw is Map ? TimedConfig.fromMap(raw) : null;
      if (schedule != null &&
          (!schedule.isOpen ||
              schedule.duration < 5 ||
              schedule.duration > 1440)) {
        continue;
      }
      DateTime read(String key) =>
          DateTime.fromMicrosecondsSinceEpoch(row[key] as int, isUtc: true);
      final window = _Window(read('start'), read('end'), schedule);
      if (!window.start.isBefore(window.end)) continue;
      if (row['slot'] is int && schedule != null) {
        window.firstSlot = read('slot');
      }
      _windows.putIfAbsent(kind as String, () => []).add(window);
    }
  }

  void clear() {
    _unanswered.clear();
    _settings.clear();
    _times.clear();
    _windows.clear();
  }

  void configure(String kind, TimedConfig value) {
    final prior = _settings[kind];
    if (!value.isOpen || value.duration < 5 || value.duration > 1440) {
      _unanswered.remove(kind);
      // OFF stops expecting future measurements; it must not erase an
      // anchored historical gap for the same ring.
      final existing = _windows[kind];
      existing?.removeWhere((w) => w.firstSlot == null);
      if (existing == null || existing.isEmpty) {
        _windows.remove(kind);
        _times.remove(kind);
      }
    } else {
      // A confirmed old range keeps its own cadence. A new setting cannot
      // prove or reinterpret an old slot. Retire only unanchored hints.
      bool changed(TimedConfig old) =>
          old.duration != value.duration ||
          old.startHour != value.startHour ||
          old.startMin != value.startMin ||
          old.endHour != value.endHour ||
          old.endMin != value.endMin;
      _windows[kind]?.removeWhere(
        (w) =>
            w.firstSlot == null && w.schedule != null && changed(w.schedule!),
      );
      if (prior != null && changed(prior) && !known.contains(kind)) {
        _times.remove(kind);
      }
      for (final window in _windows[kind] ?? <_Window>[]) {
        window.schedule ??= value;
      }
    }
    _settings[kind] = value;
    _evaluate(kind);
  }

  void reconnect(DateTime lost, DateTime ready) {
    if (!lost.isBefore(ready)) return;
    for (final kind in const ['hr', 'bo', 'pressure']) {
      // Until a settings read, retain a hint only. A cold session has
      // no authority to infer ON, OFF, or a cadence for this metric.
      final config = _settings[kind];
      if (config != null &&
          (!config.isOpen || config.duration < 5 || config.duration > 1440)) {
        continue;
      }
      final windows = _windows.putIfAbsent(kind, () => []);
      final start = lost.toUtc(), end = ready.toUtc();
      // Do not drop the 33rd gap during connection flapping. Deduplicate
      // identical callbacks without merging across a proven connected period.
      if (!windows.any((w) => w.start == start && w.end == end)) {
        windows.add(_Window(start, end, config));
      }
      _evaluate(kind);
    }
  }

  void saved(String kind, Iterable<DateTime> timestamps) {
    if (_settings[kind]?.isOpen == false && !known.contains(kind)) return;
    final samples = _times.putIfAbsent(kind, () => {});
    samples.addAll(timestamps.where((time) => time.isUtc));
    _evaluate(kind);
    const limit = PeriodicSampleCoverage.maxSlots + 2;
    if (samples.length > limit) {
      final sorted = samples.toList()..sort();
      samples.removeAll(sorted.take(sorted.length - limit));
    }
  }

  void _evaluate(String kind) {
    final windows = _windows[kind];
    if (windows == null) return;
    const tolerance = Duration(minutes: 1);
    final samples = (_times[kind] ?? <DateTime>{}).toList()..sort();
    windows.removeWhere((window) {
      final config = window.schedule;
      if (config == null) return false;
      final cadence = Duration(minutes: config.duration);
      final allDay =
          config.startHour == 0 &&
          config.startMin == 0 &&
          config.endHour == 23 &&
          config.endMin == 59;
      if (window.firstSlot == null && allDay) {
        final before = samples
            .where((at) => at.isBefore(window.start))
            .toList();
        if (before.length >= 2 &&
            (before.last.difference(before[before.length - 2]) - cadence)
                    .abs() <=
                tolerance) {
          final distance = window.start.difference(before.last).inMicroseconds;
          final periods = (distance - 1) ~/ cadence.inMicroseconds + 1;
          window.firstSlot = before.last.add(cadence * periods);
        }
      }
      final slot = window.firstSlot;
      if (slot == null) {
        // With no phase evidence, retire only the retry hint when real
        // samples span the window. Never label this a confirmed recovery.
        final inside = samples
            .where(
              (at) => !at.isBefore(window.start) && at.isBefore(window.end),
            )
            .toList();
        if (inside.isEmpty ||
            inside.first.difference(window.start) >= cadence ||
            window.end.difference(inside.last) > cadence) {
          return false;
        }
        for (var i = 1; i < inside.length; i++) {
          if (inside[i].difference(inside[i - 1]) > cadence + tolerance) {
            return false;
          }
        }
        return true;
      }
      if (!slot.isBefore(window.end)) return true;
      return PeriodicSampleCoverage.evaluate(
        metric: kind,
        startUtc: slot,
        endUtc: window.end,
        interval: cadence,
        tolerance: tolerance,
        persisted: samples.map(
          (t) => PeriodicSampleIdentity(metric: kind, measuredAtUtc: t),
        ),
      ).hasCompleteCoverage;
    });
    if (windows.isEmpty) _windows.remove(kind);
  }
}
