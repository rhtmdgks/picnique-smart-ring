import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:file/file.dart';
import 'package:file/local.dart';
import 'package:flutter/services.dart';

enum Observation {
  enabled,
  disabled,
  snapshot,
  launch,
  foreground,
  background,
  connected,
  disconnected,
  sdkManualDisconnect,
  sdkAuthenticationFailed,
  sdkDisconnectUnknown,
  connecting,
  linkFailed,
  menu,
  manualDisconnect,
  settingsRead,
  settingsReply,
  settingsWrite,
  settingsMismatch,
  settingsFailed,
  manualStart,
  manualAck,
  manualDeviceStarted,
  manualSample,
  manualTerminal,
  manualSdkTerminal,
  manualEndedWithoutSample,
  manualNotWorn,
  manualComplete,
  manualFailed,
  stopAck,
  stopFailed,
  startupRefresh,
  entryRefresh,
  userRefresh,
  joined,
  deferred,
  blocked,
  syncBegin,
  historyRequest,
  historyRetry,
  historyGapOpen,
  historyGapRecovered,
  historyGapUnverified,
  historyAck,
  historyResponse,
  ignoredResponse,
  bufferedHistorySaved,
  bufferedHistoryRejected,
  historyFinish,
  historyError,
  stored,
  duplicateRecord,
  saveFailed,
  syncComplete,
  historyMetricOutcome,
  syncFailed,
  noSamplesObserved,
  unobserved,
}

/// Fixed app-side categories, not clinical judgments.
enum ManualFailureReason {
  startRejected,
  startAckTimeout,
  sdkTerminalFailure,
  sdkNotWorn,
  terminalTimeout,
  terminalWithoutSample,
  linkChanged,
  localSaveFailed,
  unknown,
}

/// This indicates a received/committed response, never absence of measurement
/// on the physical ring. It also does not imply a newly inserted DB row.
enum HistoryMetricOutcome {
  persistedResponse,
  observedNotCommitted,
  noSampleObserved,
}

/// Diagnostic data never accepts free-form payloads, identifiers, or error text.
class RingDiagnostics {
  RingDiagnostics({
    this.fs = const LocalFileSystem(),
    DateTime Function()? clock,
    this.dailyBytes = 256 * 1024,
  }) : now = clock ?? DateTime.now;
  static RingDiagnostics instance = RingDiagnostics();
  static const channel = MethodChannel('picnique/backend');
  static const metrics = ['hr', 'bo', 'pressure'];
  static final _filename = RegExp(r'^Picnique-(\d{4}-\d{2}-\d{2})\.txt$');
  final FileSystem fs;
  final DateTime Function() now;
  final int dailyBytes;
  final _elapsed = Stopwatch()..start();
  final _random = Random.secure();
  Directory? _logs, _export;
  String _session = '';
  bool _enabled = false;
  int _generation = 0;
  int? get generation => enabled ? _generation : null;
  bool get enabled => _enabled;
  bool get hasLoss => _lost > 0;
  bool get available => _logs != null;
  int _sync = 0, _pending = 0, _lost = 0;
  int? _offset, _lastDelta;
  String? _lastDay;
  Future<void> _tail = Future.value();
  Future<void> get drained => _tail;
  File get _optIn => _logs!.childFile('enabled');
  File _file(String day) => _logs!.childFile('Picnique-$day.txt');
  static String day(DateTime t) => t.toIso8601String().substring(0, 10);
  static String metric(String kind) => switch (kind) {
    'hr' => 'hr',
    'bo' || 'bloodOxy' => 'bo',
    'pressure' => 'pressure',
    'sleep' => 'sleep',
    _ => 'other',
  };

  Future<void>? _opening;
  Future<void> initialize() =>
      _opening ??= _open().whenComplete(() => _opening = null);
  Future<void> _open() async {
    if (available) return;
    try {
      final roots = await channel
          .invokeMapMethod<String, String>('diagnosticDirectories')
          .timeout(const Duration(seconds: 3));
      if (roots == null) return;
      _export = fs.directory(roots['export']!);
      _logs = await fs.directory(roots['logs']!).create(recursive: true);
      _enabled = await _optIn.exists();
      if (_enabled) _start(Observation.launch);
      _queue(() async {
        await _prune(day(now()));
        await _expireCopies();
      });
    } catch (_) {
      _logs = null;
      _enabled = false;
    }
  }

  void _start(Observation event) {
    _session = List.generate(
      8,
      (_) => _random.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ).join();
    _generation++;
    _sync = 0;
    _lastDelta = _offset = null;
    note(event);
    if (event == Observation.launch) note(Observation.unobserved);
  }

  Future<void> toggle(bool value) async {
    if (value == enabled) return;
    if (value) {
      await _optIn.writeAsString('1', flush: true);
      _enabled = true;
      _start(Observation.enabled);
    } else {
      await _optIn.delete();
      note(Observation.disabled);
      _enabled = false;
    }
  }

  void _queue(Future<void> Function() action) {
    if (_pending >= 512) {
      _lost++;
      return;
    }
    _pending++;
    _tail = _tail.then((_) async {
      try {
        await action();
      } catch (_) {
        _lost++;
      } finally {
        _pending--;
      }
    });
  }

  void note(
    Observation event, {
    String? kind,
    int? records,
    int? items,
    int? inserted,
    int? duplicates,
    int? rejected,
    List<int>? times,
    bool? on,
    int? minutes,
    bool? ready,
    bool? linked,
    bool? manual,
    bool? timedOut,
    bool? foreground,
    ManualFailureReason? manualFailure,
    HistoryMetricOutcome? metricOutcome,
    int? sdkCode,
    bool? sdkSuccess,
    bool? typedMetric,
  }) {
    if (!enabled) return;
    if (_pending >= 512) {
      _lost++;
      return;
    }
    try {
      if (event == Observation.syncBegin) _sync++;
      final stamp = now();
      final localDay = day(stamp);
      final offset = stamp.timeZoneOffset.inMinutes;
      final elapsed = _elapsed.elapsedMilliseconds;
      final delta = stamp.millisecondsSinceEpoch - elapsed;
      final shifted =
          _lastDelta != null &&
          ((_lastDelta! - delta).abs() > 60000 || offset != _offset);
      _lastDelta = delta;
      _offset = offset;
      final row = <String, Object>{
        'utc': stamp.toUtc().toIso8601String(),
        'local': stamp.toIso8601String(),
        'offsetMin': offset,
        'session': _session,
        'elapsedMs': elapsed,
        if (shifted) 'clockOrSuspendGap': true,
        if (_lost > 0) 'omitted': _lost,
        'event': event.name,
        // New exports identify this outcome schema without device/user IDs.
        if (event == Observation.launch || event == Observation.enabled)
          'diagnosticSchema': 3,
        if (event != Observation.ignoredResponse &&
            _sync > 0 &&
            (event.index >= Observation.syncBegin.index &&
                event.index <= Observation.noSamplesObserved.index) &&
            manual != true)
          'sync': _sync,
        if (kind != null) 'metric': metric(kind),
        'ready': ?ready,
        'linked': ?linked,
        'foreground': ?foreground,
        'manual': ?manual,
        'on': ?on,
        'intervalMin': ?minutes,
        'records': ?records,
        'items': ?items,
        'inserted': ?inserted,
        'duplicates': ?duplicates,
        'rejected': ?rejected,
        'timeout': ?timedOut,
        if (manualFailure != null) 'manualFailure': manualFailure.name,
        if (metricOutcome != null) 'metricOutcome': metricOutcome.name,
        // SDK status codes only; no free-form message or native payload.
        if (sdkCode != null && sdkCode >= -32768 && sdkCode <= 65535)
          'sdkCode': sdkCode,
        'sdkSuccess': ?sdkSuccess,
        'typedMetric': ?typedMetric,
        if (times != null && times.isNotEmpty) ...{
          'firstUtcSec': times.first,
          'lastUtcSec': times.last,
          'sampleUtcSec': times.take(2048).toList(),
          if (times.length > 2048) 'timesOmitted': times.length - 2048,
        },
      };
      _lost = 0;
      _queue(() => _append(localDay, row));
    } catch (_) {
      _lost++;
    }
  }

  Future<void> _append(String key, Map<String, Object> row) async {
    if (_lastDay != key) {
      await _prune(key);
      await _expireCopies();
      _lastDay = key;
    }
    final file = _file(key);
    final line = '${jsonEncode(row)}\n';
    final size = utf8.encode(line).length;
    if (size > dailyBytes) {
      _lost++;
      return;
    }
    if (await file.exists() && await file.length() + size > dailyBytes) {
      final old = await file.readAsBytes();
      final cut = old.indexOf(10, old.length ~/ 2);
      final tmp = _logs!.childFile('rotate.tmp');
      row['rotated'] = true;
      final next = utf8.encode('${jsonEncode(row)}\n');
      if (next.length > dailyBytes) {
        _lost++;
        return;
      }
      await tmp.writeAsBytes([
        if (cut >= 0 && old.length - cut - 1 + next.length <= dailyBytes)
          ...old.skip(cut + 1),
        ...next,
      ]);
      await tmp.rename(file.path);
    } else {
      await file.writeAsString(line, mode: FileMode.append);
    }
  }

  Future<List<String>> _days() async {
    final keys = <String>[];
    await for (final f in _logs!.list(followLinks: false)) {
      final key = _filename.firstMatch(f.basename)?.group(1);
      if (key != null && f is File) keys.add(key);
    }
    return keys..sort((a, b) => b.compareTo(a));
  }

  Future<void> _prune(String today) async {
    final start = DateTime.parse(
      '${today}T00:00:00Z',
    ).subtract(const Duration(days: 29));
    final days = await _days();
    var slots = 29;
    for (final d in days) {
      if (d == today) continue;
      if (d.compareTo(day(start)) < 0 || slots-- <= 0) await _file(d).delete();
    }
    final tmp = _logs!.childFile('rotate.tmp');
    if (await tmp.exists()) await tmp.delete();
  }

  Future<void> _expireCopies({bool all = false}) async {
    if (!await _export!.exists()) return;
    await for (final f in _export!.list(followLinks: false)) {
      if (f is File &&
          _filename.hasMatch(f.basename) &&
          (all ||
              now().difference(await f.lastModified()).abs() >=
                  const Duration(hours: 1))) {
        await f.delete();
      }
    }
  }

  // Serialize snapshots and rotation with appends. Only UI requests await I/O.
  Future<T> _exclusive<T>(Future<T> Function() action) {
    final result = _tail.then((_) => action());
    _tail = result.then<void>((_) {}, onError: (Object _) {});
    return result;
  }

  Future<List<String>> dates() => _exclusive(_dates);
  Future<List<String>> _dates() async {
    await _prune(day(now()));
    return _days();
  }

  Future<List<Map<String, dynamic>>> read(String key) => _exclusive(() async {
    if (!(await _dates()).contains(key)) return [];
    final rows = <Map<String, dynamic>>[];
    for (final line in await _file(key).readAsLines()) {
      try {
        final row = jsonDecode(line) as Map<String, dynamic>;
        if (row['local'] is String &&
            (row['local'] as String).length >= 19 &&
            row['event'] is String) {
          rows.add(row);
        }
      } catch (_) {}
    }
    return rows;
  });

  Future<void> clear() async {
    if (enabled) await toggle(false);
    await _exclusive(() async {
      for (final key in await _days()) {
        await _file(key).delete();
      }
      await _expireCopies(all: true);
      final tmp = _logs!.childFile('rotate.tmp');
      if (await tmp.exists()) await tmp.delete();
      _lost = 0;
    });
  }

  Future<void> share(List<String> selected) async {
    final attachments = await _exclusive(() async {
      final keys = await _dates();
      if (selected.isEmpty ||
          selected.toSet().length != selected.length ||
          !selected.every(keys.contains)) {
        throw StateError('invalid range');
      }
      await _export!.create(recursive: true);
      await _expireCopies(all: true);
      final files = <String>[];
      for (final key in selected) {
        final original = _file(key);
        await original.copy(_export!.childFile(original.basename).path);
        files.add(original.basename);
      }
      return files;
    });
    if (await channel.invokeMethod<bool>('shareDiagnosticFiles', attachments) !=
        true) {
      throw StateError('share unavailable');
    }
  }
}
