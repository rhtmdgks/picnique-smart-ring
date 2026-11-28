import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:picnique_rosary_healthcare_smartring/db/app_db.dart';
import 'package:picnique_rosary_healthcare_smartring/ring/commands/hr_history_command.dart';
import 'package:picnique_rosary_healthcare_smartring/ring/commands/spo2_command.dart';
import 'package:picnique_rosary_healthcare_smartring/ring/commands/stress_history_command.dart';
import 'package:picnique_rosary_healthcare_smartring/services/ring_firmware_history_sync.dart';

void main() {
  late AppDatabase db;

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
  });

  tearDown(() => db.close());

  test('saveHeartLog inserts samples and ignores duplicates', () async {
    final day = DateTime(2026, 7, 17);
    final log = HeartRateLog(
      samples: [
        HeartRateSample(bpm: 72, timestamp: day.add(const Duration(hours: 8))),
        HeartRateSample(bpm: 80, timestamp: day.add(const Duration(hours: 9))),
        HeartRateSample(bpm: 0, timestamp: day.add(const Duration(hours: 10))),
      ],
      dayStart: day,
      intervalMinutes: 10,
    );

    final first = await RingFirmwareHistorySync.saveHeartLog(
      log,
      deviceAddress: 'AA:BB',
      database: db,
    );
    final second = await RingFirmwareHistorySync.saveHeartLog(
      log,
      deviceAddress: 'AA:BB',
      database: db,
    );

    expect(first, 2);
    expect(second, 0);
    final rows = await db.select(db.heartDetails).get();
    expect(rows.length, 2);
    expect(rows.map((r) => r.bpm).toSet(), {72, 80});
    expect(rows.every((r) => r.source == 'firmwareAuto'), isTrue);
  });

  test('saveSpo2Samples skips invalid percent', () async {
    final samples = [
      Spo2Sample(timestamp: DateTime(2026, 7, 17, 8), percent: 98),
      Spo2Sample(timestamp: DateTime(2026, 7, 17, 9), percent: 0),
      Spo2Sample(timestamp: DateTime(2026, 7, 17, 10), percent: 120),
    ];

    final n = await RingFirmwareHistorySync.saveSpo2Samples(
      samples,
      deviceAddress: 'AA:BB',
      database: db,
    );

    expect(n, 1);
    final rows = await db.select(db.bloodOxygenDetails).get();
    expect(rows.single.spo2, 98);
  });

  test('saveStressSamples inserts and ignores duplicates', () async {
    final samples = [
      StressHistorySample(value: 29, timestamp: DateTime(2026, 7, 17, 11)),
      StressHistorySample(value: 0, timestamp: DateTime(2026, 7, 17, 12)),
      StressHistorySample(value: 40, timestamp: DateTime(2026, 7, 17, 13)),
    ];

    final first = await RingFirmwareHistorySync.saveStressSamples(
      samples,
      deviceAddress: 'AA:BB',
      database: db,
    );
    final second = await RingFirmwareHistorySync.saveStressSamples(
      samples,
      deviceAddress: 'AA:BB',
      database: db,
    );

    expect(first, 2);
    expect(second, 0);
    final rows = await db.select(db.stressDetails).get();
    expect(rows.length, 2);
    expect(rows.every((r) => r.source == 'firmwareAuto'), isTrue);
  });
}
