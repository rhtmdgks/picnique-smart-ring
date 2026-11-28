import 'dart:convert';
import 'package:drift/drift.dart';
import 'package:rwfit_ble/rwfit_ble.dart';
import '../../db/app_db.dart';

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
  ''');
  Future<void> prepare() => _ensureSchema();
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

  Future<void> save(String deviceId, SyncResult result) async {
    await _ensureSchema();
    for (final record in result.data) {
      final payload = jsonEncode(_canonical(record));
      await db.transaction(() async {
        final existing = await db.customSelect(
          'SELECT 1 FROM rwfit_source_records WHERE device_id = ? AND kind = ? AND payload = ?',
          variables: [Variable.withString(deviceId), Variable.withString(result.type), Variable.withString(payload)],
        ).get();
        if (existing.isNotEmpty) return;
        final projected = await _project(result.type, record);
        await db.customStatement(
          'INSERT INTO rwfit_source_records(device_id, kind, payload, received_at, projection) VALUES (?, ?, ?, ?, ?)',
          [deviceId, result.type, payload, DateTime.now().millisecondsSinceEpoch ~/ 1000,
           projected ? 'chart' : 'raw_only'],
        );
      });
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
  Future<Map<DateTime, Map<String, int>>> activityTotalsByDay(String deviceId) async {
    final result = <DateTime, Map<String, int>>{};
    for (final payload in await _activityPayloads(deviceId)) {
      final day = _activityDay(payload);
      final steps = _integer(payload['totalSteps']);
      final distance = _integer(payload['totalDistance']);
      final calorie = payload['totalCalorie'];
      if (day == null || steps == null || steps < 0 || distance == null ||
          distance < 0 || calorie is! num || !calorie.isFinite || calorie < 0) {
        continue;
      }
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

  Future<List<Map>> _activityPayloads(String deviceId) async {
    await _ensureSchema();
    final rows = await db.customSelect(
      'SELECT payload FROM rwfit_source_records WHERE device_id = ? AND kind = ? '
      'ORDER BY received_at DESC, rowid DESC',
      variables: [Variable.withString(deviceId), Variable.withString('step')],
    ).get();
    return rows.map((row) => jsonDecode(row.read<String>('payload')) as Map).toList();
  }

  /// Returns only actual firmware time bins, never a fraction of a daily total.
  Future<List<RwfitActivityBin>> activityBins(String deviceId, DateTime day) async {
    final local = day.toLocal();
    final start = DateTime(local.year, local.month, local.day);
    final end = DateTime(local.year, local.month, local.day + 1);
    final byTime = <DateTime, RwfitActivityBin>{};
    int? selectedInterval;
    for (final payload in await _activityPayloads(deviceId)) {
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

  Future<bool> _project(String type, Map<String, dynamic> record) async {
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
          if (found.isEmpty) await db.insertHeartDetail(HeartDetailsCompanion.insert(date: date, bpm: value, source: Value(source)));
        } else if (type == 'bo') {
          final found = await (db.select(db.bloodOxygenDetails)..where((t) => t.date.equals(date) & t.spo2.equals(value))).get();
          if (found.isEmpty) await db.insertSpO2(BloodOxygenDetailsCompanion.insert(date: date, spo2: value, source: Value(source)));
        } else {
          final found = await (db.select(db.stressDetails)..where((t) => t.date.equals(date) & t.stress.equals(value))).get();
          if (found.isEmpty) await db.insertStress(StressDetailsCompanion.insert(date: date, stress: value, source: Value(source)));
        }
      }
      return validSample;
    }
    if (items.length != raw.length) return false;
    if (type == 'sleep') {
      final start = _time(record['beginTime']);
      final end = _time(record['endTime']);
      const stages = {0: 5, 1: 2, 2: 3, 3: 4};
      if (start == null || end == null || !end.isAfter(start)) return false;
      if (items.any((item) => (_integer(item['len']) ?? 0) <= 0 || !stages.containsKey(_integer(item['sleepType'])))) return false;
      final minutes = items.fold<int>(0, (sum, item) => sum + _integer(item['len'])!);
      if (start.add(Duration(minutes: minutes)) != end) return false;
      var cursor = start;
      final day = DateTime(end.year, end.month, end.day);
      for (final item in items) {
        final next = cursor.add(Duration(minutes: _integer(item['len'])!));
        await db.into(db.sleepDetails).insert(SleepDetailsCompanion.insert(
          date: day, start: cursor, end: next, type: stages[_integer(item['sleepType'])]!),
          mode: InsertMode.insertOrIgnore);
        cursor = next;
      }
      return true;
    }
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
}

class RwfitActivityBin {
  const RwfitActivityBin(this.at, this.steps, this.meters, this.calories);
  final DateTime at;
  final int steps, meters, calories;
}
