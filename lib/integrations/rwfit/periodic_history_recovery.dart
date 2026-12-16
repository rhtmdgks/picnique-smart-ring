import 'package:rwfit_ble/rwfit_ble.dart';

import 'periodic_sample_coverage.dart';

class _Window {
  _Window(this.start, this.end);
  final DateTime start;
  final DateTime end;
  DateTime? firstSlot;
}

/// Session-local evidence for one binding. A successful history transfer by
/// itself cannot close an interval. Only call saved() after a committed save.
class PeriodicHistoryRecovery {
  final _settings = <String, TimedConfig>{};
  final _times = <String, Set<DateTime>>{};
  final _windows = <String, List<_Window>>{};

  Set<String> get known => {
    for (final e in _windows.entries)
      if (e.value.any((w) => w.firstSlot != null)) e.key,
  };
  Set<String> get unverified => {
    for (final e in _windows.entries)
      if (e.value.any((w) => w.firstSlot == null)) e.key,
  };
  Set<String> get pending => _windows.keys.toSet();
  bool get hasConfiguredWindow => _windows.keys.any(_settings.containsKey);

  void clear() {
    _settings.clear();
    _times.clear();
    _windows.clear();
  }

  void configure(String kind, TimedConfig value) {
    final prior = _settings[kind];
    if (!value.isOpen ||
        value.duration < 5 ||
        value.duration > 1440 ||
        (prior != null &&
            (prior.isOpen != value.isOpen ||
                prior.duration != value.duration ||
                prior.startHour != value.startHour ||
                prior.startMin != value.startMin ||
                prior.endHour != value.endHour ||
                prior.endMin != value.endMin))) {
      _windows.remove(kind);
      _times.remove(kind);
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
      // Keep separate outages separate. During a flap storm retain the
      // earliest unresolved windows without growing an unbounded queue.
      if (windows.length < 32) {
        windows.add(_Window(lost.toUtc(), ready.toUtc()));
      }
      _evaluate(kind);
    }
  }

  void saved(String kind, Iterable<DateTime> timestamps) {
    if (_settings[kind]?.isOpen == false) return;
    final samples = _times.putIfAbsent(kind, () => {});
    samples.addAll(timestamps.where((time) => time.isUtc));
    _evaluate(kind);
    if (samples.length > 256) {
      final sorted = samples.toList()..sort();
      samples.removeAll(sorted.take(sorted.length - 256));
    }
  }

  void _evaluate(String kind) {
    final windows = _windows[kind];
    final config = _settings[kind];
    if (windows == null || config == null) return;
    final cadence = Duration(minutes: config.duration);
    const tolerance = Duration(minutes: 1);
    final samples = (_times[kind] ?? <DateTime>{}).toList()..sort();
    final allDay =
        config.startHour == 0 &&
        config.startMin == 0 &&
        config.endHour == 23 &&
        config.endMin == 59;
    windows.removeWhere((window) {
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
