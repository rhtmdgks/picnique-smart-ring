import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart';
import 'package:picnique_rosary_healthcare_smartring/core/enum/measurement_source.dart';
import 'package:picnique_rosary_healthcare_smartring/db/app_db.dart';
import 'package:picnique_rosary_healthcare_smartring/providers/db/db_manager.dart';
import 'package:picnique_rosary_healthcare_smartring/ring/repository/ring_repository.dart';
import 'package:picnique_rosary_healthcare_smartring/services/ring_measurement_store.dart';

/// Dart BLE 스택에서 반지 펌웨어 정기 측정분 → Drift DB 직접 병합.
///
/// 네이티브 pending 큐 경로를 대체한다. `collectHealthIfIdle` /
/// `syncRecent3DaysHeartToDb` 가 여기로 모인다.
class RingFirmwareHistorySync {
  RingFirmwareHistorySync._();

  static const MeasurementSource _source = MeasurementSource.firmwareAuto;

  /// 연결 중 정기 pull. [days]일치 HR + stress(0x37) + (big-data 있으면) SpO₂.
  static Future<int> collectConnected({
    int days = 1,
    String? deviceAddress,
  }) async {
    final repo = RingRepository.instance;
    if (!repo.isConnected || !repo.isDiscoveryComplete) return 0;

    final addr = deviceAddress ?? repo.deviceAddress;
    var saved = 0;

    try {
      saved += await syncHeartDays(days: days, deviceAddress: addr);
    } catch (e) {
      debugPrint('[FW_SYNC] heart collect failed: $e');
    }

    try {
      saved += await syncStressDays(days: days, deviceAddress: addr);
    } catch (e) {
      debugPrint('[FW_SYNC] stress collect failed: $e');
    }

    try {
      saved += await syncSpo2History(deviceAddress: addr);
    } catch (e) {
      debugPrint('[FW_SYNC] spo2 collect failed: $e');
    }

    debugPrint('[FW_SYNC] collectConnected saved=$saved days=$days');
    return saved;
  }

  /// 최근 [days]일 HR 로그(0x15)를 DB에 upsert.
  static Future<int> syncHeartDays({
    int days = 3,
    String? deviceAddress,
  }) async {
    final repo = RingRepository.instance;
    if (!repo.isConnected || !repo.isDiscoveryComplete) return 0;

    await DbManager.I.open();
    final addr = deviceAddress ?? repo.deviceAddress;
    final now = DateTime.now();
    var saved = 0;

    for (var offset = 0; offset < days; offset++) {
      final day = DateTime(now.year, now.month, now.day)
          .subtract(Duration(days: offset));
      try {
        final log = await repo.hrHistory.fetchDayLog(day);
        if (log == null) {
          debugPrint(
            '[FW_SYNC] HR day=${_dayKey(day)} — no data',
          );
          continue;
        }
        final n = await saveHeartLog(log, deviceAddress: addr);
        saved += n;
        debugPrint(
          '[FW_SYNC] HR day=${_dayKey(day)} samples=${log.samples.length} '
          'inserted=$n',
        );
      } catch (e) {
        debugPrint('[FW_SYNC] HR day=${_dayKey(day)} failed: $e');
      }
    }
    return saved;
  }

  /// SpO₂ big-data history → DB.
  static Future<int> syncSpo2History({String? deviceAddress}) async {
    final repo = RingRepository.instance;
    if (!repo.isConnected || !repo.isDiscoveryComplete) return 0;
    if (!repo.hasBigDataChannel) {
      debugPrint('[FW_SYNC] spo2 skipped — big-data channel missing');
      return 0;
    }

    await DbManager.I.open();
    final samples = await repo.spo2.fetchHistory();
    if (samples.isEmpty) {
      debugPrint('[FW_SYNC] spo2 — no samples');
      return 0;
    }
    final n = await saveSpo2Samples(
      samples,
      deviceAddress: deviceAddress ?? repo.deviceAddress,
    );
    debugPrint('[FW_SYNC] spo2 samples=${samples.length} inserted=$n');
    return n;
  }

  /// 최근 [days]일 stress 로그(0x37) — SDK offset 0..6 상한.
  static Future<int> syncStressDays({
    int days = 3,
    String? deviceAddress,
  }) async {
    final repo = RingRepository.instance;
    if (!repo.isConnected || !repo.isDiscoveryComplete) return 0;

    await DbManager.I.open();
    final addr = deviceAddress ?? repo.deviceAddress;
    final limit = days.clamp(1, 7);
    var saved = 0;

    for (var offset = 0; offset < limit; offset++) {
      try {
        final log = await repo.stressHistory.fetchDaysAgo(offset);
        if (log == null || log.samples.isEmpty) {
          debugPrint('[FW_SYNC] stress daysAgo=$offset — no data');
          continue;
        }
        final n = await saveStressSamples(
          log.samples,
          deviceAddress: addr,
        );
        saved += n;
        debugPrint(
          '[FW_SYNC] stress daysAgo=$offset samples=${log.samples.length} '
          'inserted=$n',
        );
      } catch (e) {
        debugPrint('[FW_SYNC] stress daysAgo=$offset failed: $e');
      }
    }
    return saved;
  }

  /// [HeartRateLog] samples → heart_details (dedupeKey 대조 후 insertOrIgnore).
  static Future<int> saveHeartLog(
    HeartRateLog log, {
    String? deviceAddress,
    AppDatabase? database,
  }) async {
    final valid = log.samples.where((s) => s.bpm > 0).toList();
    if (valid.isEmpty) return 0;
    final db = database ?? await _openDb();

    final from = valid
        .map((s) => s.timestamp)
        .reduce((a, b) => a.isBefore(b) ? a : b);
    final to = valid
        .map((s) => s.timestamp)
        .reduce((a, b) => a.isAfter(b) ? a : b);
    final existing = await (db.select(db.heartDetails)
          ..where((t) => t.date.isBetweenValues(from, to)))
        .get();
    final existingKeys = existing
        .map((r) => r.dedupeKey)
        .whereType<String>()
        .toSet();

    var inserted = 0;
    await db.transaction(() async {
      for (final sample in valid) {
        final key = RingMeasurementStore.buildDedupeKey(
          deviceAddress: deviceAddress,
          stream: 'heart',
          date: sample.timestamp,
          source: _source,
        );
        if (!existingKeys.add(key)) continue;
        await db.into(db.heartDetails).insert(
              HeartDetailsCompanion.insert(
                date: sample.timestamp,
                bpm: sample.bpm,
                source: Value(_source.name),
                dedupeKey: Value(key),
              ),
              mode: InsertMode.insertOrIgnore,
            );
        inserted++;
      }
    });
    return inserted;
  }

  static Future<int> saveSpo2Samples(
    List<Spo2Sample> samples, {
    String? deviceAddress,
    AppDatabase? database,
  }) async {
    final valid = samples
        .where((s) => s.percent > 0 && s.percent <= 100)
        .toList();
    if (valid.isEmpty) return 0;
    final db = database ?? await _openDb();

    final from = valid
        .map((s) => s.timestamp)
        .reduce((a, b) => a.isBefore(b) ? a : b);
    final to = valid
        .map((s) => s.timestamp)
        .reduce((a, b) => a.isAfter(b) ? a : b);
    final existing = await (db.select(db.bloodOxygenDetails)
          ..where((t) => t.date.isBetweenValues(from, to)))
        .get();
    final existingKeys = existing
        .map((r) => r.dedupeKey)
        .whereType<String>()
        .toSet();

    var inserted = 0;
    await db.transaction(() async {
      for (final sample in valid) {
        final key = RingMeasurementStore.buildDedupeKey(
          deviceAddress: deviceAddress,
          stream: 'spo2',
          date: sample.timestamp,
          source: _source,
        );
        if (!existingKeys.add(key)) continue;
        await db.into(db.bloodOxygenDetails).insert(
              BloodOxygenDetailsCompanion.insert(
                date: sample.timestamp,
                spo2: sample.percent,
                source: Value(_source.name),
                dedupeKey: Value(key),
              ),
              mode: InsertMode.insertOrIgnore,
            );
        inserted++;
      }
    });
    return inserted;
  }

  static Future<int> saveStressSamples(
    List<StressHistorySample> samples, {
    String? deviceAddress,
    AppDatabase? database,
  }) async {
    final valid = samples.where((s) => s.value > 0).toList();
    if (valid.isEmpty) return 0;
    final db = database ?? await _openDb();

    final from = valid
        .map((s) => s.timestamp)
        .reduce((a, b) => a.isBefore(b) ? a : b);
    final to = valid
        .map((s) => s.timestamp)
        .reduce((a, b) => a.isAfter(b) ? a : b);
    final existing = await (db.select(db.stressDetails)
          ..where((t) => t.date.isBetweenValues(from, to)))
        .get();
    final existingKeys = existing
        .map((r) => r.dedupeKey)
        .whereType<String>()
        .toSet();

    var inserted = 0;
    await db.transaction(() async {
      for (final sample in valid) {
        final key = RingMeasurementStore.buildDedupeKey(
          deviceAddress: deviceAddress,
          stream: 'stress',
          date: sample.timestamp,
          source: _source,
        );
        if (!existingKeys.add(key)) continue;
        await db.into(db.stressDetails).insert(
              StressDetailsCompanion.insert(
                date: sample.timestamp,
                stress: sample.value,
                source: Value(_source.name),
                dedupeKey: Value(key),
              ),
              mode: InsertMode.insertOrIgnore,
            );
        inserted++;
      }
    });
    return inserted;
  }

  static Future<AppDatabase> _openDb() async {
    await DbManager.I.open();
    return DbManager.I.appDB;
  }

  static String _dayKey(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}'
      '${d.month.toString().padLeft(2, '0')}'
      '${d.day.toString().padLeft(2, '0')}';
}
