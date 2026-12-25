import '../../services/ring_diagnostics.dart';
import 'dart:convert';
import 'package:drift/drift.dart';
import 'package:rwfit_ble/rwfit_ble.dart';
import 'periodic_sample_coverage.dart';
import '../../db/app_db.dart';
import '../../ring/time/ring_clock_codec.dart';
import '../../services/sleep_session_classifier.dart';
import '../../core/enum/sleep.dart';

/// SDK-normalized values, NOT raw MiniProgram packet values.
/// Unknown shapes are archived verbatim and are never guessed into chart rows.
class RwfitHistoryStore {
  RwfitHistoryStore(this.db);
  final AppDatabase db;
  Future<void>? _schema;
  Future<void> _ensureSchema() => _schema ??= db.customStatement('''
    CREATE TABLE IF NOT EXISTS rwfit_source_records (
      device_id TEXT NOT NULL, kind TEXT NOT NULL, payload TEXT NOT NULL,
      received_at INTEGER NOT NULL, projection TEXT NOT NULL,
      PRIMARY KEY(device_id, kind, payload))
  ''').catchError((Object error, StackTrace stack) {
    _schema = null;
    Error.throwWithStackTrace(error, stack);
  });

  Future<void>? _recoverySchema;
  Future<void> _ensureRecoverySchema() => _recoverySchema ??= db.customStatement('''
    CREATE TABLE IF NOT EXISTS rwfit_history_recovery (
      device_id TEXT PRIMARY KEY, windows TEXT NOT NULL)
  ''').catchError((Object error, StackTrace stack) {
    _recoverySchema = null;
    Error.throwWithStackTrace(error, stack);
  });

  Future<void> saveRecovery(String ring, String snapshot) async {
    await _ensureRecoverySchema();
    if (snapshot == '[]') {
      await db.customStatement('DELETE FROM rwfit_history_recovery WHERE device_id = ?', [ring]);
    } else {
      await db.customStatement('INSERT OR REPLACE INTO rwfit_history_recovery(device_id, windows) VALUES (?, ?)', [ring, snapshot]);
    }
  }

  Future<List<dynamic>> readRecovery(String ring) async {
    await _ensureRecoverySchema();
    final row = await db.customSelect('SELECT windows FROM rwfit_history_recovery WHERE device_id = ?',
      variables: [Variable.withString(ring)]).getSingleOrNull();
    return row == null ? const [] : jsonDecode(row.read<String>('windows')) as List;
  }

  // Reuse only attributed firmware timestamps, excluding manual readings and
  // other peers. Older evidence outside the bounded read stays unresolved.
  Future<Set<DateTime>> recoveryTimes(String device, String kind) async {
    await _ensureSchema();
    final times = <DateTime>{};
    const limit = PeriodicSampleCoverage.maxSlots + 2;
    for (var offset = 0; offset < limit && times.length < limit; offset += 64) {
      final rows = await db.customSelect(
        'SELECT payload FROM rwfit_source_records WHERE device_id = ? AND kind = ? '
        'ORDER BY rowid DESC LIMIT 64 OFFSET ?',
        variables: [Variable.withString(device), Variable.withString(kind), Variable.withInt(offset)]).get();
      for (final row in rows) {
        final payload = jsonDecode(row.read<String>('payload')) as Map<String, dynamic>;
        times.addAll(vitalSampleTimes(SyncResult(type: kind, data: [payload])));
      }
      if (rows.length < 64) break;
    }
    return times;
  }

  Future<void>? _sleepBackfill;

  Future<void> prepare() async {
    await _ensureSchema();
    await (_sleepBackfill ??= _backfillSleep().catchError((Object error, StackTrace stack) {
      _sleepBackfill = null;
      Error.throwWithStackTrace(error, stack);
    }));
  }

  Future<void> _backfillSleep() async {
    final old = await db.customSelect(
      "SELECT device_id, payload FROM rwfit_source_records WHERE kind = 'sleep' "
      "AND projection IN ('chart', 'raw_only') ORDER BY received_at, rowid",
    ).get();
    for (final row in old) {
      await db.transaction(() async {
        final device = row.read<String>('device_id');
        final payload = row.read<String>('payload');
        final record = Map<String, dynamic>.from(jsonDecode(payload) as Map);
        final projected = await _project(device, 'sleep', record);
        await db.customStatement(
          "UPDATE rwfit_source_records SET projection = ? WHERE device_id = ? AND kind = 'sleep' AND payload = ?",
          [projected ? 'sleep_v2' : 'sleep_unprojected', device, payload],
        );
      });
    }
  }
  int? _integer(dynamic value) => value is int ? value :
      value is num && value.isFinite && value == value.roundToDouble() ? value.toInt() : null;
  DateTime? _time(dynamic value) {
    final seconds = _integer(value);
    if (seconds == null || seconds <= 0 || seconds > 253402300799) return null;
    return DateTime.fromMillisecondsSinceEpoch(seconds * 1000);
  }
  Object? _canonical(Object? value) {
    if (value is Map) {
      final keys = value.keys.map((key) => key.toString()).toList()..sort();
      return {for (final key in keys) key: _canonical(value[key])};
    }
    if (value is List) return value.map(_canonical).toList();
    return value;
  }

  /// Real firmware measurement timestamps only; never substitute receipt time.
  List<DateTime> vitalSampleTimes(SyncResult result) {
    final field = const {'hr': 'hr', 'bo': 'bloodOxy', 'pressure': 'pressure'}[result.type];
    if (field == null) return const [];
    final times = <DateTime>[];
    for (final record in result.data) {
      final items = record['items'];
      if (items is! List || record['source'] == 'realtime') continue;
      for (final item in items.whereType<Map>()) {
        final at = _time(item['time']);
        final value = _integer(item[field]);
        if (at != null && value != null && value > 0 &&
            (result.type == 'hr' || value <= 100)) times.add(at.toUtc());
      }
    }
    return times..sort();
  }

  // Count before deduplication; this does not prove persistence.
  int observeResponse(SyncResult result) {
    final times = vitalSampleTimes(result);
    final items = result.data.fold<int>(0,
        (sum, record) => sum + (record['items'] is List ? (record['items'] as List).length : 0));
    RingDiagnostics.instance.note(Observation.historyResponse,
      kind: result.type, records: result.data.length, items: items,
      times: times.map((at) => at.millisecondsSinceEpoch ~/ 1000).toList(),
      rejected: RingDiagnostics.metrics.contains(result.type) ? items - times.length : null);
    return times.length;
  }

  Future<void> save(String deviceId, SyncResult result) async {
    await prepare();
    for (final record in result.data) {
      final payload = jsonEncode(_canonical(record));
      final audit = RingDiagnostics.instance.enabled &&
          RingDiagnostics.metrics.contains(result.type) ? _ProjectionAudit() : null;
      var repeated = false;
      await db.transaction(() async {
        final existing = await db.customSelect(
          'SELECT 1 FROM rwfit_source_records WHERE device_id = ? AND kind = ? AND payload = ?',
          variables: [Variable.withString(deviceId), Variable.withString(result.type), Variable.withString(payload)],
        ).get();
        if (existing.isNotEmpty) {
          repeated = true;
          return;
        }
        final projected = await _project(deviceId, result.type, record, audit);
        await db.customStatement(
          'INSERT INTO rwfit_source_records(device_id, kind, payload, received_at, projection) VALUES (?, ?, ?, ?, ?)',
          [deviceId, result.type, payload, DateTime.now().millisecondsSinceEpoch ~/ 1000,
           result.type == 'sleep'
               ? (projected ? 'sleep_v2' : 'sleep_unprojected')
               : (projected ? 'chart' : 'raw_only')],
        );
      });
      // Drift has committed. A duplicate envelope never enters the chart filter.
      RingDiagnostics.instance.note(repeated ? Observation.duplicateRecord : Observation.stored,
        kind: result.type, manual: record['source'] == 'realtime', records:1,
        inserted: audit?.inserted, duplicates: audit?.duplicates);
    }
  }

  /// Read the vendor's complete-day totals without distributing hourly or
  /// summary-only firmware data into invented 15-minute chart points.
  Future<Map<String, int>?> activityTotals(String deviceId, DateTime localDay) async {
    await _ensureSchema();
    final day = localDay.toLocal();
    final first = DateTime(day.year, day.month, day.day);
    final end = DateTime(day.year, day.month, day.day + 1);
    final key = '${day.year.toString().padLeft(4, '0')}'
        '${day.month.toString().padLeft(2, '0')}${day.day.toString().padLeft(2, '0')}';
    final rows = await db.customSelect(
      r"""
      WITH daily_steps AS (
        SELECT payload, received_at, rowid AS archive_id,
          REPLACE(TRIM(COALESCE(json_extract(payload, '$.date'), '')), '-', '') AS day_label,
          json_extract(payload, '$.time') AS day_time
        FROM rwfit_source_records WHERE device_id = ? AND kind = 'step'
      )
      SELECT payload FROM daily_steps
      WHERE day_label = ? OR (
        (LENGTH(day_label) <> 8 OR day_label GLOB '*[^0-9]*')
        AND day_time >= ? AND day_time < ?
      )
      ORDER BY received_at DESC, archive_id DESC
      """,
      variables: [
        Variable.withString(deviceId),
        Variable.withString(key),
        Variable.withInt(first.millisecondsSinceEpoch ~/ 1000),
        Variable.withInt(end.millisecondsSinceEpoch ~/ 1000),
      ],
    ).get();
    for (final row in rows) {
      final payload = jsonDecode(row.read<String>('payload')) as Map;
      final steps = _integer(payload['totalSteps']);
      final distance = _integer(payload['totalDistance']);
      final calorie = payload['totalCalorie'];
      if (steps == null || steps < 0 || distance == null || distance < 0 ||
          calorie is! num || !calorie.isFinite || calorie < 0) {
        continue;
      }
      return {'totalSteps': steps, 'walkDistance': distance, 'calorie': calorie.round()};
    }
    return null;
  }

  /// Totals grouped by the same firmware day rule as the dashboard.
  Future<Map<DateTime, Map<String, int>>> activityTotalsByDay(String deviceId, {bool requireClosedDay = false}) async {
    final result = <DateTime, Map<String, int>>{};
    for (final (payload, received) in await _activityPayloads(deviceId)) {
      final day = _activityDay(payload);
      final steps = _integer(payload['totalSteps']);
      final distance = _integer(payload['totalDistance']);
      final calorie = payload['totalCalorie'];
      if (day == null || steps == null || steps < 0 || distance == null ||
          distance < 0 || calorie is! num || !calorie.isFinite || calorie < 0) {
        continue;
      }
      if (requireClosedDay && received.isBefore(DateTime(day.year, day.month, day.day + 1))) continue;
      result.putIfAbsent(day, () => {
        'totalSteps': steps, 'walkDistance': distance, 'calorie': calorie.round(),
      });
    }
    return result;
  }

  DateTime? _activityDay(Map payload) {
    final label = (payload['date']?.toString() ?? '').trim().replaceAll('-', '');
    if (RegExp(r'^\d{8}$').hasMatch(label)) {
      final y = int.parse(label.substring(0, 4));
      final m = int.parse(label.substring(4, 6));
      final d = int.parse(label.substring(6, 8));
      final date = DateTime(y, m, d);
      return date.year == y && date.month == m && date.day == d ? date : null;
    }
    final date = _time(payload['time']);
    return date == null ? null : DateTime(date.year, date.month, date.day);
  }

  Future<List<(Map, DateTime)>> _activityPayloads(String deviceId) async {
    await _ensureSchema();
    final rows = await db.customSelect(
      'SELECT payload,received_at FROM rwfit_source_records WHERE device_id = ? AND kind = ? '
      'ORDER BY received_at DESC, rowid DESC',
      variables: [Variable.withString(deviceId), Variable.withString('step')],
    ).get();
    return rows.map((row) => (jsonDecode(row.read<String>('payload')) as Map, _time(row.read<int>('received_at'))!)).toList();
  }

  /// Returns only actual firmware time bins, never a fraction of a daily total.
  Future<List<RwfitActivityBin>> activityBins(String deviceId, DateTime day) async {
    final local = day.toLocal();
    final start = DateTime(local.year, local.month, local.day);
    final end = DateTime(local.year, local.month, local.day + 1);
    final byTime = <DateTime, RwfitActivityBin>{};
    int? selectedInterval;
    for (final (payload, _) in await _activityPayloads(deviceId)) {
      final interval = _integer(payload['activityDataInterval']);
      final items = payload['items'];
      if (selectedInterval != null && interval != selectedInterval) continue;
      if (interval == null || interval <= 0 || 60 % interval != 0 ||
          items is! List || (_activityDay(payload) != null && _activityDay(payload) != start)) {
        continue;
      }
      for (final item in items.whereType<Map>()) {
        final at = _time(item['time']);
        final steps = _integer(item['steps']);
        final meters = _integer(item['distance']);
        final cal = item['calorie'];
        if (at == null || at.isBefore(start) || !at.isBefore(end) ||
            at.minute % interval != 0 || at.second != 0 ||
            steps == null || steps < 0 || meters == null || meters < 0 ||
            cal is! num || !cal.isFinite || cal < 0) {
          continue;
        }
        selectedInterval ??= interval; // Never sum overlapping firmware resolutions.
        byTime.putIfAbsent(at, () => RwfitActivityBin(at, steps, meters, cal.round()));
      }
    }
    return byTime.values.toList()..sort((a, b) => a.at.compareTo(b.at));
  }

  Future<bool> _project(String device, String type, Map<String, dynamic> record, [_ProjectionAudit? audit]) async {
    final source = record['source'] == 'realtime' ? 'appManual' : 'firmwareAuto';
    final raw = record['items'];
    if (raw is! List || raw.isEmpty) return false;
    final items = raw.whereType<Map>().map((item) => Map<String, dynamic>.from(item)).toList();
    if (const ['hr', 'bo', 'pressure'].contains(type)) {
      final field = {'hr': 'hr', 'bo': 'bloodOxy', 'pressure': 'pressure'}[type]!;
      var validSample = false;
      for (final item in items) {
        final date = _time(item['time']);
        final value = _integer(item[field]);
        // Zero is a missing/unworn value, not a valid measurement.
        if (date == null || value == null || value <= 0 ||
            (const ['bo', 'pressure'].contains(type) && value > 100)) {
          continue;
        }
        validSample = true;
        if (type == 'hr') {
          final found = await (db.select(db.heartDetails)..where((t) => t.date.equals(date) & t.bpm.equals(value))).get();
          audit?.count(found.isEmpty);
          if (found.isEmpty) await db.insertHeartDetail(HeartDetailsCompanion.insert(date: date, bpm: value, source: Value(source)));
        } else if (type == 'bo') {
          final found = await (db.select(db.bloodOxygenDetails)..where((t) => t.date.equals(date) & t.spo2.equals(value))).get();
          audit?.count(found.isEmpty);
          if (found.isEmpty) await db.insertSpO2(BloodOxygenDetailsCompanion.insert(date: date, spo2: value, source: Value(source)));
        } else {
          final found = await (db.select(db.stressDetails)..where((t) => t.date.equals(date) & t.stress.equals(value))).get();
          audit?.count(found.isEmpty);
          if (found.isEmpty) await db.insertStress(StressDetailsCompanion.insert(date: date, stress: value, source: Value(source)));
        }
      }
      return validSample;
    }
    if (items.length != raw.length) return false;
    if (type == 'sleep') return _projectSleep(device, record, items);
    // Existing charts assume 15-minute bins. Do not invent distribution for
    // devices whose SDK supplies a different activityDataInterval.
    if (type == 'step') {
      if (_integer(record['activityDataInterval']) != 15) return false;
      for (final item in items) {
        final time = _time(item['time']);
        if (time == null || time.minute % 15 != 0 || time.second != 0 ||
            ['steps', 'calorie', 'distance'].any((k) => _integer(item[k]) == null || _integer(item[k])! < 0)) return false;
      }
      for (final item in items) {
        final date = _time(item['time'])!;
        await db.insertSport(SportDetailsCompanion.insert(date: date,
          timeIndex: (date.hour * 60 + date.minute) ~/ 15,
          walkSteps: _integer(item['steps'])!, runSteps: 0,
          distance: _integer(item['distance'])!, calorie: _integer(item['calorie'])!));
      }
      return true;
    }
    return false;
  }
  Future<bool> _projectSleep(String device, Map<String, dynamic> record,
      List<Map<String,dynamic>> items) async {
    // Keep explicitly provisional firmware records in the raw archive. They
    // must not extend or replace a completed session or enter its score.
    // Unknown/absent provenance retains legacy behavior.
    if (_integer(record['isTemporary']) == 1) return false;
    final start = _time(record['beginTime']);
    final end = _time(record['endTime']);
    if (start == null || end == null || !end.isAfter(start)) return false;
    final elapsed = end.difference(start);
    const stages = {0: 5, 1: 2, 2: 3, 3: 4};
    if (items.any((item) => (_integer(item['len']) ?? 0) <= 0 ||
        !stages.containsKey(_integer(item['sleepType'])))) return false;
    final minutes = items.fold<int>(0, (sum, item) => sum + _integer(item['len'])!);
    // Durations in the SDK's stage list have minute precision. Keep both
    // observed endpoint instants and leave an unclassified sub-minute tail.
    if ((elapsed.inSeconds - minutes * 60).abs() >= 60) return false;
    final day = RingClockCodec.localDayStart(end);
    final span = SleepSessionSpan(startLocal: start, endLocal: end);
    // RWFit history describes stages, not night/nap type. Use the existing
    // duration/overlap policy and retain excluded sessions in storage.
    // Positive SDK nap tag is separate from stage finality. A missing
    // tag or default scalar zero does not establish native night category.
    final kind = _integer(record['sleepCategory']) == 1
        ? SleepSessionKind.nap
        : const SleepSessionClassifier().classify(span);
    final key = 'rwfit|${jsonEncode(device)}|${start.millisecondsSinceEpoch ~/ 1000}';
    final previous = await db.sessionBySourceKey(key);
    if (previous != null && end.isBefore(previous.endAtUtc)) return true;
    final rows = <SleepDetailsCompanion>[];
    var cursor = start;
    for (final item in items) {
      final recorded = cursor.add(Duration(minutes: _integer(item['len'])!));
      final next = recorded.isAfter(end) ? end : recorded;
      if (!next.isAfter(cursor)) return false;
      rows.add(SleepDetailsCompanion.insert(
        date: day, start: cursor.toUtc(), end: next.toUtc(),
        type: stages[_integer(item['sleepType'])]!,
      ));
      cursor = next;
    }
    final id = await db.upsertSleepSession(
      sourceKey: key,
      deviceAddress: device,
      startAtUtc: start.toUtc(),
      endAtUtc: end.toUtc(),
      wakeDayKey: RingClockCodec.localDayKey(end),
      timezoneOffsetMinutes: end.timeZoneOffset.inMinutes,
      autoKind: kind,
      source: 'rwfitFirmware',
    );
    await db.replaceSessionStages(id, rows);
    return true;
  }
}

class RwfitActivityBin {
  const RwfitActivityBin(this.at, this.steps, this.meters, this.calories);
  final DateTime at;
  final int steps, meters, calories;
}

class _ProjectionAudit {
  int inserted = 0, duplicates = 0;
  void count(bool fresh) {
    if (fresh) { inserted++; } else { duplicates++; }
  }
}
